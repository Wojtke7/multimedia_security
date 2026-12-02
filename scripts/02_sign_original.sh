#!/usr/bin/env bash
# Chain step 1: sign the original file with the first manifest.
# Usage: scripts/02_sign_original.sh [input_file] [output_file]
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
C2PATOOL="$(find_c2patool)"

IN="${1:-$DATA_DIR/original.jpg}"
EXT="${IN##*.}"
OUT="${2:-$OUT_DIR/01_signed.$EXT}"
mkdir -p "$OUT_DIR"

[[ -f "$CERT_DIR/signer.key" ]] || bash "$ROOT_DIR/scripts/01_gen_certs.sh"

MANIFEST="$OUT_DIR/manifest_01_original.resolved.json"
python3 "$ROOT_DIR/scripts/lib/with_signer.py" "$MANIFEST_DIR/01_original.json" \
  "$CERT_DIR/signer-chain.pem" "$CERT_DIR/signer.key" "$MANIFEST"

log "Signing $IN -> $OUT"
"$C2PATOOL" "$IN" -m "$MANIFEST" -o "$OUT" -f >/dev/null
echo "OK: $OUT"
