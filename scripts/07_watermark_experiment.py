#!/usr/bin/env python3
"""Measure local TrustMark recovery alongside C2PA validation."""

import argparse
import base64
import csv
import json
import math
import platform
import shutil
import subprocess
import sys
import tempfile
from importlib.metadata import version
from pathlib import Path

from PIL import Image, ImageChops, ImageStat, features
from trustmark import TrustMark

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "data/original.jpg"
ALGORITHM = "com.adobe.trustmark.Q"
SCHEMA = TrustMark.Encoding.BCH_4
WATERMARK_ID = "01110100100110100100110001001100101011100101100110010110000101110111"
SOFT_BINDING = f"{SCHEMA}*{WATERMARK_ID}"


def sign(source, destination, certificates, c2patool, marked):
    manifest = json.loads((ROOT / "manifests/01_original.json").read_text())
    manifest["title"] = destination.stem
    manifest["claim_generator_info"] = [{"name": "projekt-c2pa-osoba3", "version": "1.0.0"}]
    if marked:
        manifest["assertions"][0]["data"]["actions"].append(
            {"action": "c2pa.watermarked.bound"}
        )
        # c2patool 0.29.1 encodes the JSON byte array as a CBOR byte string.
        value = list(SOFT_BINDING.encode("ascii"))
        manifest["assertions"].append({
            "label": "c2pa.soft-binding",
            "kind": "Cbor",
            "data": {"alg": ALGORITHM, "blocks": [{"scope": {}, "value": value}]},
        })

    definition = certificates.parent / f"{destination.stem}.json"
    resolved = definition.with_suffix(".resolved.json")
    definition.write_text(json.dumps(manifest), encoding="utf-8")
    subprocess.run([
        sys.executable, ROOT / "scripts/lib/with_signer.py", definition,
        certificates / "signer-chain.pem", certificates / "signer.key", resolved,
    ], check=True, umask=0o077)
    subprocess.run(
        [*c2patool, source, "-m", resolved, "-o", destination],
        check=True, stdout=subprocess.DEVNULL,
    )


def verify(image, c2patool, trust_args, reports, name):
    result = subprocess.run(
        [*c2patool, image, *trust_args],
        text=True, capture_output=True,
    )
    report_file = reports / f"{name}.json"
    if result.returncode:
        state = "absent" if "No claim found" in result.stderr else "error"
        report_file.write_text(json.dumps({
            "state": state, "returncode": result.returncode,
            "stderr": result.stderr, "stdout": result.stdout,
        }, indent=2) + "\n", encoding="utf-8")
        return state, None

    report = json.loads(result.stdout)
    report_file.write_text(result.stdout, encoding="utf-8")
    return report["validation_state"], report["manifests"][report["active_manifest"]]


def matches_binding(manifest, value):
    encoded = base64.b64encode(value.encode("ascii")).decode("ascii")
    report_value = f"b64'{encoded}'"
    return any(
        assertion["data"].get("alg") == ALGORITHM
        and any(block.get("value") == report_value for block in assertion["data"]["blocks"])
        for assertion in manifest["assertions"]
        if assertion["label"] == "c2pa.soft-binding"
    )


def compare_evidence(state, manifest, decoded_value, lookup_state):
    if not decoded_value:
        return "insufficient_evidence"
    if state == "Trusted" and any(
        assertion["label"] == "c2pa.soft-binding"
        and assertion["data"].get("alg") == ALGORITHM
        for assertion in manifest["assertions"]
    ):
        return (
            "same_identifier" if matches_binding(manifest, decoded_value)
            else "identifier_conflict"
        )
    if state == "absent" and lookup_state == "matched":
        return "archived_manifest_found"
    return "insufficient_evidence"


def create_samples(source, directory):
    directory.mkdir()
    copied = directory / "byte_copy.jpg"
    shutil.copyfile(source, copied)
    with Image.open(source) as image:
        # Sample only the decoded pixels. Each new encoding starts from the same
        # signed file and has no inherited metadata from the Pillow image.
        pixels = Image.frombytes("RGB", image.size, image.convert("RGB").tobytes())
    resized = pixels.resize(
        (1600, round(pixels.height * 1600 / pixels.width)), Image.Resampling.LANCZOS
    )
    crop_width = round(pixels.width * 0.55)
    crop_height = round(pixels.height * 0.75)
    left = (pixels.width - crop_width) // 2
    top = (pixels.height - crop_height) // 2
    cropped = pixels.crop((left, top, left + crop_width, top + crop_height))

    samples = [copied]
    for filename, image, options in [
        ("jpeg_q92.jpg", pixels, {"quality": 92}),
        ("jpeg_q61_progressive.jpg", pixels, {"quality": 61, "progressive": True}),
        ("resize_1600_jpeg_q92.jpg", resized, {"quality": 92}),
        ("webp_q80.webp", pixels, {"quality": 80, "lossless": False}),
        ("center_crop_jpeg_q92.jpg", cropped, {"quality": 92}),
    ]:
        path = directory / filename
        image.save(path, **options)
        samples.append(path)
    return samples


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work-dir", type=Path, default=ROOT / "tools/watermark/runs")
    parser.add_argument("--results-dir", type=Path, default=ROOT / "results/watermark")
    parser.add_argument(
        "--c2patool", type=Path,
        default=ROOT / "tools/watermark/c2patool-0.29.1/c2patool/c2patool",
    )
    args = parser.parse_args()
    if not args.c2patool.is_file() or not features.check("webp"):
        parser.error("The c2patool binary and Pillow with WebP support are required.")
    c2patool = [args.c2patool.resolve(), "--settings", ROOT / "config/c2pa-settings.toml"]
    tool_version = subprocess.check_output([*c2patool, "--version"], text=True).strip()
    if tool_version != "c2patool 0.29.1":
        parser.error(f"The experiment expects c2patool 0.29.1, found {tool_version}.")

    args.work_dir.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="run-", dir=args.work_dir.resolve()))
    reports = work / "reports"
    reports.mkdir()
    scripts = work / "scripts"
    scripts.mkdir()
    for name in ("common.sh", "01_gen_certs.sh"):
        shutil.copyfile(ROOT / "scripts" / name, scripts / name)
    pki = subprocess.run(
        ["bash", scripts / "01_gen_certs.sh"],
        text=True, stdout=subprocess.PIPE, check=True, umask=0o077,
    )
    certificates = work / "certs"
    trust_args = [
        "trust",
        "--trust_anchors", certificates / "trust-anchors.pem",
        "--trust_config", ROOT / "config/trust-config.cfg",
    ]

    model = TrustMark(
        device="cpu", model_type="Q", encoding_type=SCHEMA, loadRemover=False, verbose=False
    )
    with Image.open(SOURCE) as image:
        original = image.convert("RGB")
    control = work / "control.jpg"
    marked = work / "marked.jpg"
    original.save(control, quality=95)
    model.encode(original, WATERMARK_ID, MODE="binary").save(marked, quality=95)
    with Image.open(control) as control_image, Image.open(marked) as marked_image:
        difference = ImageChops.difference(control_image, marked_image)
        mse = sum(value ** 2 for value in ImageStat.Stat(difference).rms) / 3
        psnr = 10 * math.log10(255 ** 2 / mse) if mse else math.inf

    archive = work / "archive"
    archive.mkdir()
    signed_marked = archive / "signed_marked.jpg"
    signed_control = archive / "signed_control.jpg"
    sign(marked, signed_marked, certificates, c2patool, marked=True)
    sign(control, signed_control, certificates, c2patool, marked=False)
    index = {ALGORITHM: {SOFT_BINDING: signed_marked.name}}
    (archive / "index.json").write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")
    index = json.loads((archive / "index.json").read_text(encoding="utf-8"))

    rows = []
    for cohort, source in [("marked", signed_marked), ("control", signed_control)]:
        for path in create_samples(source, work / cohort):
            report_name = f"{cohort}__{path.stem}"
            state, manifest = verify(path, c2patool, trust_args, reports, report_name)
            with Image.open(path) as image:
                image_format = image.format
                width, height = image.size
                identifier, detected, schema = model.decode(image.convert("RGB"), MODE="binary")

            decoded_value = f"{schema}*{identifier}" if detected else ""
            candidate = index[ALGORITHM].get(decoded_value)
            lookup_state = "not_attempted"
            archive_state = ""
            if detected:
                if not candidate:
                    lookup_state = "not_found"
                elif not (archive / candidate).is_file():
                    lookup_state = "archive_missing"
                else:
                    archive_state, archived_manifest = verify(
                        archive / candidate, c2patool, trust_args, reports, "archive__marked"
                    )
                    if archive_state != "Trusted":
                        lookup_state = "archive_untrusted"
                    elif not matches_binding(archived_manifest, decoded_value):
                        lookup_state = "binding_mismatch"
                    else:
                        lookup_state = "matched"

            rows.append({
                "cohort": cohort, "operation": path.stem, "format": image_format,
                "width": width, "height": height, "embedded_manifest": state,
                "watermark_detected": detected, "decoded_schema": schema if detected else "",
                "decoded_id": identifier if detected else "",
                "exact_id_match": decoded_value == SOFT_BINDING,
                "archive_lookup": lookup_state,
                "archive_validation": archive_state,
                "consistency": compare_evidence(state, manifest, decoded_value, lookup_state),
            })
            print(f"{report_name}: {state}, watermark={detected}, archive={lookup_state}")

    args.results_dir.mkdir(parents=True, exist_ok=True)
    shutil.copytree(reports, args.results_dir / "reports", dirs_exist_ok=True)
    with (args.results_dir / "measurements.csv").open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)
    openssl = next(
        line.split("OpenSSL: ", 1)[1].split("\x1b", 1)[0]
        for line in pki.stdout.splitlines()
        if "OpenSSL: " in line
    )
    environment = {
        "platform": platform.platform(),
        "python": platform.python_version(),
        **{package: version(package) for package in ("trustmark", "torch", "torchvision", "Pillow")},
        "c2patool": tool_version,
        "openssl": openssl,
        "model": "Q",
        "device": "cpu",
        "error_correction": "BCH_4",
        "watermark_id": WATERMARK_ID,
        "baseline_jpeg_quality": 95,
        "baseline_psnr_db": round(psnr, 4) if math.isfinite(psnr) else None,
    }
    (args.results_dir / "environment.json").write_text(
        json.dumps(environment, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Samples and signed archive: {work}")


if __name__ == "__main__":
    main()
