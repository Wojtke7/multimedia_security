# TrustMark and C2PA provenance recovery

On the project image, the TrustMark identifier located the verified source manifest after **4 of 5 local image transformations** that removed the embedded manifest. The decoder returned no identifier after the center crop. The untouched unmarked control produced one unrelated identifier with zero archive matches.

## Method

The experiment uses the [public-domain project image](../../data/LICENSE.md) at 1920 × 1362. It creates a marked JPEG and an unmarked control with identical JPEG quality settings (95). TrustMark Q adds a 68-bit binary identifier with BCH_4 error correction before signing. PSNR between the JPEG baselines, measured over their decoded RGB pixels, was **41.47 dB**.

Both baselines use the project's test certificate profile and trust settings. The marked manifest includes `c2pa.watermarked.bound` and a signed `c2pa.soft-binding` assertion. c2patool 0.29.1 encodes the assertion value as a CBOR byte string. The project's 0.27.23 accepted the newer output as `Trusted` in the pilot, but its own signing path encoded the value as text when given Adobe's text-form example. The watermark experiment pins 0.29.1 for authoring and validation. [C2PA 2.3 §18.10](https://spec.c2pa.org/specifications/specifications/2.3/specs/C2PA_Specification.html#_soft_binding) · [SDK issue #2689](https://github.com/contentauth/c2pa-rs/issues/2689)

Each variant starts from the same signed baseline in its cohort. The lookup uses the algorithm, decoded error-correction schema and exact identifier as the key. It checks the signature and hard binding of the *archived signed JPG* using the experiment's local trust anchor. It then compares the signed soft-binding value with the decoder output. The recovered history describes the archived source. The transformed copy is associated with that source through the watermark.

## Results

| Operation | Embedded C2PA on both samples | Exact marked ID | Verified archive match | Control detection |
| --- | --- | --- | --- | --- |
| Byte copy | Trusted | Yes | Yes | Yes, unrelated ID |
| JPEG quality 92 | Absent | Yes | Yes | No |
| Progressive JPEG quality 61 | Absent | Yes | Yes | No |
| Resize to 1600 × 1135, JPEG quality 92 | Absent | Yes | Yes | No |
| Lossy WebP quality 80 | Absent | Yes | Yes | No |
| Center crop to 1056 × 1022, JPEG quality 92 | Absent | No detection | No | No |

The control's raw detection returned BCH_3 (schema 3) and an identifier absent from the archive. Estimating the false-positive rate would require independent controls. A second run reproduced all 12 measurement rows byte for byte.

[Measurements](measurements.csv) · [Environment](environment.json) · [Archived manifest validation](reports/archive__marked.json)

## Risk of conflicting provenance

Nemecek et al. describe an *Integrity Clash* when independently verified signals give opposing accounts of an image's origin. Their watermark carries a claim about AI generation. Here the watermark carries an identifier, so its provenance statements come from the signed history found through that identifier. A valid signature and a successful decode each establish a different part of the evidence. Neither resolves a disagreement between origin claims. [Nemecek et al., arXiv:2603.02378v2, §4.5 and §6](https://arxiv.org/html/2603.02378v2)

- If the trusted embedded manifest and decoded watermark refer to the same version but give different identifiers for the same algorithm, report an identifier conflict.
- If trusted manifests make opposite origin claims about the same creation step, report a provenance conflict. A claim of AI generation and a claim of later human editing can both hold.
- If only the archive match exists, show the recovered source history and identify it as archival. If neither source yields sufficient evidence, report the origin as unresolved.

The sample images test identifier recovery. The origin rules apply to the claims the verifier receives. This run covers one image, one watermark configuration, a private test PKI and local transformations. The [earlier platform samples](../platforms/RESULTS.md) were collected without this mark. They informed the selected input sizes and formats.

The identifier comparison passed six checks using the measured archive manifest and controlled inputs. The checks covered agreement, conflict, unavailable detection, successful archive recovery, no archive match and verifier error.

## Reproduce on macOS

From the repository root, with OpenSSL 3 available:

```bash
mkdir -p tools/watermark/c2patool-0.29.1
uv venv --python 3.12 tools/watermark/.venv
uv pip install --python tools/watermark/.venv/bin/python \
  trustmark==0.9.2 torch==2.16.0 torchvision==0.29.2 Pillow==13.0.0
curl -fsSL https://github.com/contentauth/c2patool/releases/download/v0.29.1/v0.29.1-universal-apple-darwin.zip \
  -o tools/watermark/c2patool-0.29.1/release.zip
printf '%s  %s\n' 49a4adcb4e44b8649b6d9a1bd7b7da81418c7be7a304202f29b16f6a8023b73b tools/watermark/c2patool-0.29.1/release.zip \
  | shasum -a 256 -c \
  && unzip -q tools/watermark/c2patool-0.29.1/release.zip -d tools/watermark/c2patool-0.29.1
tools/watermark/.venv/bin/python scripts/07_watermark_experiment.py
```

TrustMark downloads its Q model on first use. The script prints the directory containing the test samples and signed archive. It creates a fresh test PKI for each run, so signatures, certificate serial numbers and manifest IDs can vary. The comparison targets the recorded detection, lookup and validation states.
