# Content provenance with C2PA – signing chain

Multimedia security course project, topic 15. This part builds a **reproducible content-signing chain**
using only open tools:

1. generate a test public key infrastructure (Root CA → Intermediate CA → signing certificate matching the C2PA certificate profile),
2. sign an openly licensed image with a first C2PA manifest (`c2pa.created`),
3. edit the image (crop, sepia, downscale) and add a **second manifest** in which the signed original is an `ingredient` (`parentOf` relationship),
4. verify the result.

## Quick start

```bash
scripts/run_all.sh
```

The script downloads a pinned `c2patool` release into `tools/` (no global install), generates the certificates,
runs the whole chain and writes the c2patool reports to `results/` (conditions: `results/ENVIRONMENT.md`).

To verify the committed output without re-signing:

```bash
tools/c2patool-0.27.23/c2patool out/02_edited_signed.jpg trust --trust_anchors certs/trust-anchors.pem --trust_config config/trust-config.cfg
```

## Requirements

| Tool                | Version used                      | Source                                                                                                                  |
| ------------------- | --------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| c2patool (c2pa-rs)  | 0.27.23                           | downloaded automatically by `scripts/00_setup_tools.sh` from the `contentauth/c2pa-rs` GitHub releases, SHA-256 checked |
| OpenSSL             | 3.x (tested with 3.6.2)           | `brew install openssl@3`; the LibreSSL bundled with macOS is not enough. Another binary can be set with `OPENSSL=...`   |
| ImageMagick         | 7.x (`magick`) or 6.x (`convert`) | `brew install imagemagick`                                                                                              |
| Python              | 3.8+ (standard library only)      |                                                                                                                         |
| curl, unzip, shasum | system                            |                                                                                                                         |

macOS only (tested on Apple Silicon).

The scripts set `C2PATOOL_SETTINGS=config/c2pa-settings.toml` so that a global
`~/.config/c2pa/c2pa.toml` cannot affect the results.

## Repository layout

```
data/original.jpg              input image (public domain, see data/LICENSE.md)
manifests/                     manifest definitions (JSON)
config/trust-config.cfg        allowed EKUs for trust validation
config/c2pa-settings.toml      neutral c2patool settings file
scripts/00_setup_tools.sh      download the pinned c2patool into tools/
scripts/01_gen_certs.sh        test PKI: Root CA, Intermediate CA, signing certificate
scripts/02_sign_original.sh    sign the original (manifest 1)
scripts/03_edit_and_resign.sh  edit + sign with the parent as ingredient (manifest 2)
scripts/04_verify.sh           verification (S1, S2), saves c2patool reports
scripts/05_environment.sh      records experimental conditions (versions, checksums, certificate)
scripts/run_all.sh             the whole chain in one command
scripts/lib/                   Python helper that adds the signer to a manifest
certs/                         public certificates from the last run (*.key files are not committed)
out/                           output files (signed original, signed edited file)
results/                       c2patool JSON reports, manifest tree, ENVIRONMENT.md
```

## Method

### 1. Test PKI (`01_gen_certs.sh`)

All keys are ECDSA P-256 and signatures use `es256` (ecdsa-with-SHA256). The signing certificate follows the
X.509 certificate profile of the [C2PA 2.3 specification](https://spec.c2pa.org/):

| Field                                             | Value                                                     | Why                                                         |
| ------------------------------------------------- | --------------------------------------------------------- | ----------------------------------------------------------- |
| `basicConstraints`                                | `critical, CA:FALSE`                                      | end-entity certificate, cannot issue others                 |
| `keyUsage`                                        | `critical, digitalSignature`                              | required by C2PA                                            |
| `extendedKeyUsage`                                | `emailProtection`, `documentSigning (1.3.6.1.5.5.7.3.36)` | C2PA requires a non-empty EKU without `anyExtendedKeyUsage` |
| `subjectKeyIdentifier` / `authorityKeyIdentifier` | present                                                   | chain building and validation                               |
| issuer                                            | Intermediate CA (not self-signed)                         | C2PA rejects self-signed signing certificates               |

`c2patool` receives the chain `signer.pem + intermediate-ca.pem`. The Root CA (`certs/trust-anchors.pem`) is used
only as the trust anchor during verification. The script checks the chain with `openssl verify`.

### 2. Signing the original (`02_sign_original.sh`, `manifests/01_original.json`)

The manifest contains a `c2pa.actions` assertion with `c2pa.created` and the IPTC digital source type `print`
(digitised print), plus a `stds.schema-org.CreativeWork` assertion with the licence and source link. `c2patool` adds a
hard binding hash (`c2pa.hash.data`) and a thumbnail, and signs the claim (COSE_Sign1).

### 3. Edit and second manifest (`03_edit_and_resign.sh`, `manifests/02_edit.json`)

ImageMagick crops the image (centre 55%×75%), applies an 80% sepia tone and downscales it to 1024 px width. `-strip` removes the old
manifest from the edited file, as a typical editor would. Then `c2patool -p 01_signed.jpg` signs the result with a new manifest
containing `c2pa.cropped`, `c2pa.color_adjustments` and `c2pa.resized`. The signed original is embedded as a `parentOf`
ingredient together with its manifest store, and the tool adds a `c2pa.opened` action itself. The final file therefore holds
**two manifests**: the active one (edit) and the original's manifest.

### 4. Verification (`04_verify.sh`)

| Scenario | What it checks                                    | Expected result                                       |
| -------- | ------------------------------------------------- | ----------------------------------------------------- |
| S1       | signed original, with trust anchor                | `Trusted`                                             |
| S2       | edited file with two manifests, with trust anchor | `Trusted`, ingredient `ingredient.manifest.validated` |

## Experimental conditions

The full record is in [`results/ENVIRONMENT.md`](results/ENVIRONMENT.md). The experiment was run on 2026-11-30 on macOS 27.2 (arm64)
with c2patool 0.27.23, OpenSSL 3.6.2, ImageMagick 7.1.1-46 and Python 3.10.14. Input: `data/original.jpg`
(SHA-256 `c8ee99db…1b68`). Verification was local, without timestamping and without revocation checks (OCSP/CRL).

## Results

From the reports `results/S1_signed_trusted.json` and `results/S2_edited_trusted.json`:

| Scenario           | Result                                                                                 | Manifests | Active manifest actions                                                 |
| ------------------ | -------------------------------------------------------------------------------------- | --------- | ----------------------------------------------------------------------- |
| S1 signed original | **Trusted**                                                                            | 1         | `c2pa.created`                                                          |
| S2 edited          | **Trusted** (ingredient: `ingredient.manifest.validated`, `signingCredential.trusted`) | 2         | `c2pa.opened`, `c2pa.cropped`, `c2pa.color_adjustments`, `c2pa.resized` |

Both scenarios matched the expected result. The manifest tree of the final file is in
`results/S2_edited_tree.txt`.

## Interpretation

- **The provenance chain works:** after editing, the verifier sees both the new actions and the signed manifest of the original,
  and separately confirms its integrity (`ingredient.manifest.validated`). The history "created → cropped / filtered / resized" is cryptographically linked.
- **Trust depends on the trust anchor:** the result is `Trusted` only because the verifier is given our Root CA. Our test CA is
  not on the C2PA trust list, so public verifiers (e.g. contentcredentials.org/verify) will show the signer as untrusted.
  This is expected, not a defect of the chain.

## Limitations

- The PKI is a local test PKI: not on the C2PA trust list, no OCSP/CRL, no timestamp (TSA). Without a timestamp,
  signature validity depends on the certificate validity period (825 days).
- **Reproducibility applies to validation results, not file bytes.** ECDSA signatures are randomised, and manifest IDs (UUIDs)
  and keys are generated on every run, so the files in `out/` and the `urn:c2pa:…` IDs in `results/` differ between runs.
  The validation states and codes in the table are stable.
- The edit is done by ImageMagick, which does not support C2PA. The edit manifest declares the actions, but nothing checks that they
  match the actual pixel changes. This is one route to contradictions between the manifest and the content (cf. arXiv:2603.02378).
- The ingredient shows up as "Untitled" in the manifest tree, because c2patool 0.27.23 does not carry over the parent's file name. This does not affect validation.
- The [watermark experiment](results/watermark/RESULTS.md) tests whether an open pixel watermark can locate the archived source manifest after local image transformations.

## Licences

- Input image: public domain (details and checksum in [`data/LICENSE.md`](data/LICENSE.md)).
- c2patool / c2pa-rs: MIT or Apache-2.0 (downloaded, not redistributed in this repository).
- Certificates in `certs/` are for testing only and are not fit for any other purpose. Private keys are not published.

## References

- C2PA, _Content Credentials: C2PA Technical Specification_, version 2.3 – https://spec.c2pa.org/
- _Authenticated Contradictions from Desynchronized Provenance and Watermarking_, arXiv:2603.02378.
- NSA and partners, _Content Credentials: Strengthening Multimedia Integrity in the Generative AI Era_, January 2025.
- World Privacy Forum, report on C2PA, September 2025.
- c2patool documentation – https://github.com/contentauth/c2pa-rs/tree/main/cli
