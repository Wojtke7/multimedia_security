#!/usr/bin/env bash
# Chain step 2: edit the signed file and add a second manifest in which the first
# (signed) file is a "parentOf" ingredient.
#
# Usage: scripts/03_edit_and_resign.sh [signed_parent] [output]
#   Edit: crop + sepia + downscale (ImageMagick).
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
C2PATOOL="$(find_c2patool)"

PARENT="${1:-$OUT_DIR/01_signed.jpg}"
EXT="${PARENT##*.}"
OUT="${2:-$OUT_DIR/02_edited_signed.$EXT}"
EDITED_RAW="$(mktemp -d)/edited_unsigned.$EXT"   # temporary, not kept
trap 'rm -rf "$(dirname "$EDITED_RAW")"' EXIT
mkdir -p "$OUT_DIR"

log "Editing $PARENT -> $EDITED_RAW"
MAGICK="$(find_magick)"
# -strip: the editor does not carry the old manifest over; the new manifest references the parent as an ingredient.
"$MAGICK" "$PARENT" -gravity center -crop 55%x75%+0+0 +repage \
  -sepia-tone 80% -resize 1024x -strip -quality 90 "$EDITED_RAW"

MANIFEST="$OUT_DIR/manifest_02_edit.resolved.json"
python3 "$ROOT_DIR/scripts/lib/with_signer.py" "$MANIFEST_DIR/02_edit.json" \
  "$CERT_DIR/signer-chain.pem" "$CERT_DIR/signer.key" "$MANIFEST"

log "Signing the edited version with parent $PARENT -> $OUT"
"$C2PATOOL" "$EDITED_RAW" -m "$MANIFEST" -p "$PARENT" -o "$OUT" -f >/dev/null
echo "OK: $OUT"
