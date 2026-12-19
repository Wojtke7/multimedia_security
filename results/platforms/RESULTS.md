# C2PA Credential Preservation After Platform Processing

## Verification methodology

Every downloaded file in `results/platforms/` was verified with the same `c2patool` command used in `scripts/04_verify.sh` (reproducible script: `scripts/06_verify_platforms.sh`):

```bash
C2PATOOL_SETTINGS=config/c2pa-settings.toml \
tools/c2patool-0.27.23/c2patool <file> trust \
  --trust_anchors certs/trust-anchors.pem \
  --trust_config config/trust-config.cfg
```

Raw `c2patool` reports (JSON, `--tree` manifest trees, and error messages) are saved in `results/platforms/reports/`.
In addition, each file was checked for format (binary headers / `file` / ImageMagick), resolution, JPEG/WebP quality and encoding, pixel difference (`RMSE` relative to the original), SHA-256 checksum, and the presence of EXIF and other metadata segments (`APP0`–`APP15`).

---

## Baseline files (before platform upload)

| Baseline file | `c2patool` result | Manifests | Format / encoding | Resolution | Size / SHA-256 (prefix) | EXIF and metadata segments |
| --- | --- | --- | --- | --- | --- | --- |
| `out/01_signed.jpg` | **Manifest present and valid (`Trusted`)** | 1 (`C2PA Test Signer`: `c2pa.created`) | JPEG baseline, q=87 | 1920×1362 | 1 007 696 B (`0f60288a05d6`) | EXIF: absent; segments: `APP11:JUMBF/C2PA` (×3) |
| `out/02_edited_signed.jpg` | **Manifest present and valid (`Trusted`)** | 2 (`C2PA Test Signer`: edit + ingredient `parentOf`) | JPEG baseline, q=90 | 1024×991 | 1 070 726 B (`b806e30540f7`) | EXIF: absent; segments: `APP0:JFIF`, `APP11:JUMBF/C2PA` (×11) |

> **EXIF note:** The source image `data/original.jpg` contained no EXIF segment (`APP1:Exif`), and the editing step (`scripts/03_edit_and_resign.sh`) also invokes ImageMagick with `-strip`. Consequently, **none of the input or downloaded files contain EXIF tags** (absent → absent). The tables therefore record both the EXIF status and actual changes to other metadata (`JFIF`, `ICC_PROFILE`, `IPTC/8BIM`, `JUMBF/C2PA`).

---

## Verification results table (3 platforms × 2 download methods × 2 files)

| Platform | Source file | Download method | File in `results/platforms/` | C2PA manifest status | `c2patool` details | Format / encoding | Resolution | Size / pixel difference (RMSE) | EXIF and remaining metadata |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Discord** | `01_signed.jpg` | App download | `discord/01_signed_discord_app.jpg` | **Manifest present and valid (`Trusted`)** | Original manifest (1), `C2PA Test Signer`, 0 errors | Unchanged: JPEG baseline, q=87 | Unchanged: 1920×1362 | 1 007 696 B — **byte-for-byte identical** (`0f60288a05d6`, RMSE=0) | EXIF: absent → absent; no metadata changes |
| **Discord** | `01_signed.jpg` | Browser Save As | `discord/01_signed_discord_web_saveas.webp` | **No manifest** | `Error: No claim found` | **Changed: WebP (VP8, lossy)** | Unchanged: 1920×1362 | 583 518 B — recompression (`f8c7a56d24cd`, RMSE=0.0163) | EXIF: absent → absent; removed `APP11:C2PA`; raw `VP8` stream with no metadata chunks |
| **Discord** | `02_edited_signed.jpg` | App download | `discord/02_edited_signed_discord_app.jpg` | **Manifest present and valid (`Trusted`)** | Complete 2-manifest chain (`ingredient.manifest.validated`), 0 errors | Unchanged: JPEG baseline, q=90 | Unchanged: 1024×991 | 1 070 726 B — **byte-for-byte identical** (`b806e30540f7`, RMSE=0) | EXIF: absent → absent; no metadata changes |
| **Discord** | `02_edited_signed.jpg` | Browser Save As | `discord/02_edited_signed_discord_web_saveas.webp` | **No manifest** | `Error: No claim found` | **Changed: WebP (VP8, lossy)** | Unchanged: 1024×991 | 270 088 B — recompression (`fd41604eedc5`, RMSE=0.0168) | EXIF: absent → absent; removed `APP0` and `APP11:C2PA`; raw `VP8` stream |
| **Facebook** | `01_signed.jpg` | App download (`original`) | `facebook/01_signed_facebook_original.jpg` | **Cryptographically valid (`Valid`), but replaced by Meta (`signingCredential.untrusted` relative to the local CA)** | Original signature removed (`ingredient.unknownProvenance`); new Meta manifest (`Meta Media Processing Services`) with `com.meta.provenance-summary.metadata` (`meta:PrunedProvenanceSummary`, `meta:historyIncomplete: true`) | Unchanged: JPEG baseline, q=87 | Unchanged: 1920×1362 | 837 643 B — headers changed (`c854573a36c6`), **pixels identical (RMSE=0)** | EXIF: absent → absent; added `APP0:JFIF` and `APP2:ICC_PROFILE (uRGB)`; `APP11:C2PA` replaced with the Meta manifest |
| **Facebook** | `01_signed.jpg` | Browser Save As | `facebook/01_signed_facebook_saveas.jpg` | **No manifest** | `Error: No claim found` | **Encoding changed: progressive JPEG, q=61** | Unchanged: 1920×1362 | 526 938 B — recompression (`6dfd6e4d097b`, RMSE=0.0176) | EXIF: absent → absent; removed `APP11:C2PA`; added `APP0:JFIF` and `APP13:IPTC/8BIM` (`Special Instructions: FBMD...`) |
| **Facebook** | `02_edited_signed.jpg` | App download (`original`) | `facebook/02_edited_signed_facebook_original.jpg` | **Cryptographically valid (`Valid`), but replaced by Meta (`signingCredential.untrusted` relative to the local CA)** | 2-manifest chain pruned to one Meta manifest (`ingredient.unknownProvenance`); original and edit actions retained only as text in `meta:PrunedProvenanceSummary` (`meta:historyIncomplete: true`) | Unchanged: JPEG baseline, q=90 | Unchanged: 1024×991 | 429 083 B — headers changed (`22616fa07500`), **pixels identical (RMSE=0)** | EXIF: absent → absent; added `APP2:ICC_PROFILE (uRGB)`; 11× `APP11:C2PA` replaced with 1 Meta manifest |
| **Facebook** | `02_edited_signed.jpg` | Browser Save As | `facebook/02_edited_signed_facebook_saveas.jpg` | **No manifest** | `Error: No claim found` | **Encoding changed: progressive JPEG, q=61** | Unchanged: 1024×991 | 241 050 B — recompression (`e0af5d41c520`, RMSE=0.0235) | EXIF: absent → absent; removed `APP11:C2PA`; added `APP13:IPTC/8BIM` (`Special Instructions: FBMD...`) |
| **WhatsApp** | `01_signed.jpg` | App download (`original`) | `whatsapp/01_signed_whatsapp_original.jpeg` | **No manifest** | `Error: No claim found` | Recompression: JPEG baseline, **q=92** (`.jpeg` extension) | **Resized: 1600×1135** (from 1920×1362) | 677 738 B — resized and recompressed (`637fe348de41`) | EXIF: absent → absent; removed `APP11:C2PA`; added `APP0:JFIF` and `APP2:ICC_PROFILE (sRGB, Google Inc. 2016)` |
| **WhatsApp** | `01_signed.jpg` | Browser Save As | `whatsapp/01_signed_whatsapp_saveas.jpeg` | **No manifest** | `Error: No claim found` | Recompression: JPEG baseline, **q=92** | **Resized: 1600×1135** (from 1920×1362) | 677 738 B — **identical to `whatsapp_original`** (`637fe348de41`) | EXIF: absent → absent; identical segment set to `whatsapp_original` |
| **WhatsApp** | `02_edited_signed.jpg` | App download (`original`) | `whatsapp/02_edited_signed_whatsapp_original.jpeg` | **No manifest** | `Error: No claim found` | Recompression: JPEG baseline, **q=92** | Unchanged: 1024×991 | 422 850 B — recompression (`d847d36d1bae`, RMSE=0.0087) | EXIF: absent → absent; removed `APP11:C2PA`; added `APP2:ICC_PROFILE (sRGB, Google Inc. 2016)` |
| **WhatsApp** | `02_edited_signed.jpg` | Browser Save As | `whatsapp/02_edited_signed_whatsapp_saveas.jpeg` | **No manifest** | `Error: No claim found` | Recompression: JPEG baseline, **q=92** | Unchanged: 1024×991 | 422 850 B — **identical to `whatsapp_original`** (`d847d36d1bae`, RMSE=0.0087) | EXIF: absent → absent; identical segment set to `whatsapp_original` |

---

## Conclusions: where credentials are lost

1. **Discord — the download path determines the result (original versus CDN proxy):**
   - Downloading the shared file through the app returns **exactly the same bytes (unchanged SHA-256)**. Both the single manifest (`01_signed`) and the two-manifest chain with an ingredient (`02_edited_signed`) verify as **`Trusted`**.
   - Browser *Save As* retrieves a **WebP (VP8)** file transcoded by the Discord proxy, and C2PA credentials are **completely lost**.

2. **Facebook — asymmetric download paths and C2PA chain pruning by Meta:**
   - Browser *Save As* returns a more highly compressed **progressive JPEG (q=61)** with Facebook's IPTC marker (`FBMD...`) and **completely removes C2PA**.
   - Downloading the original through the platform preserves pixels without recompression (`RMSE = 0`, same quality and resolution), but **removes the original cryptographic signatures and manifests from our chain** (`ingredient.unknownProvenance`). Meta (`Meta Media Foundation` / `Meta Media Processing Services`) replaces them with **its own cryptographically valid C2PA manifest (`Valid`)** containing the custom assertion `com.meta.provenance-summary.metadata` (`meta:PrunedProvenanceSummary`, `meta:historyIncomplete: true`). Earlier actions (`c2pa.created`, `c2pa.cropped`, `c2pa.color_adjustments`, `c2pa.resized`) and the signer name (`C2PA Test Signer`) remain only as a **summary without cryptographic verification of the original signature**. Relative to our local trust anchor, Meta's certificate is reported as `signingCredential.untrusted` (`Valid` instead of `Trusted`).
   - From a security-analysis perspective, this is a case of **partial trust degradation (pruning / re-signing)**: a C2PA credential formally exists, but the author's cryptographic chain has been broken and replaced with an intermediary (Meta) statement.

3. **WhatsApp — complete credential removal regardless of download method:**
   - Files downloaded through the app and browser *Save As* are **byte-for-byte identical**.
   - WhatsApp always recompresses the image to JPEG (q=92, Google `sRGB` ICC profile), downscales images above 1600 px (`1920×1362` → `1600×1135`), and **completely removes the C2PA manifest** in both cases.
   - *(Methodological note: the test covers standard sending as a photo, not as a "Document" attachment.)*

### Aggregate credential-preservation map

| Distribution path | Original author signature | Ingredient chain (`02_edited`) | C2PA manifest in resulting file |
| --- | --- | --- | --- |
| Discord — app download | Preserved (`Trusted`) | Preserved (2 manifests) | **Complete original** |
| Facebook — app download (`original`) | **Removed** (replaced with a Meta signature) | **Broken** (text summary: `PrunedProvenanceSummary`) | **Replaced by platform (`Valid`, Meta signature)** |
| Discord — browser Save As | **Lost** (transcoded to WebP) | **Lost** | **None** |
| Facebook — browser Save As | **Lost** (progressive JPEG q=61 + IPTC `FBMD`) | **Lost** | **None** |
| WhatsApp — app download | **Lost** (JPEG q=92 recompression and downscaling to 1600 px) | **Lost** | **None** |
| WhatsApp — browser Save As | **Lost** (identical to app-download file) | **Lost** | **None** |
