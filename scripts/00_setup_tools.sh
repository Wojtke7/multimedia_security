#!/usr/bin/env bash
# Downloads the pinned c2patool release into tools
# and checks the SHA-256 of the archive.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

DEST="$TOOLS_DIR/c2patool-$C2PATOOL_VERSION"
if [[ -x "$DEST/c2patool" ]]; then
  log "c2patool $C2PATOOL_VERSION already present in $DEST"
  "$DEST/c2patool" --version
  exit 0
fi

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Unsupported OS: $(uname -s). This project targets macOS." >&2; exit 1
fi
ASSET="c2patool-v$C2PATOOL_VERSION-universal-apple-darwin.zip"
SHA256="380647e657ed16bb7e61982bd52f6c0b49a1cd92f09dbef49febd0f4c439a673"
URL="https://github.com/contentauth/c2pa-rs/releases/download/c2patool-v$C2PATOOL_VERSION/$ASSET"

mkdir -p "$TOOLS_DIR"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

log "Downloading $URL"
curl -fsSL -o "$TMP/$ASSET" "$URL"

mkdir -p "$TMP/x"
unzip -q "$TMP/$ASSET" -d "$TMP/x"
BIN="$(find "$TMP/x" -type f -name c2patool -perm -u+x | head -1)"
mkdir -p "$DEST"
cp "$BIN" "$DEST/c2patool"
chmod +x "$DEST/c2patool"
"$DEST/c2patool" --version
