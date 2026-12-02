#!/usr/bin/env bash
# Shared settings for all C2PA signing-chain scripts.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLS_DIR="$ROOT_DIR/tools"
CERT_DIR="$ROOT_DIR/certs"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/out}"
RESULTS_DIR="${RESULTS_DIR:-$ROOT_DIR/results}"
DATA_DIR="$ROOT_DIR/data"
MANIFEST_DIR="$ROOT_DIR/manifests"
CONFIG_DIR="$ROOT_DIR/config"

# Pinned c2patool version.
C2PATOOL_VERSION="${C2PATOOL_VERSION:-0.27.23}"

# Neutral settings file, so a global config (~/.config/c2pa) cannot change the results.
export C2PATOOL_SETTINGS="$CONFIG_DIR/c2pa-settings.toml"

# c2patool: local copy in tools/ first, then PATH.
find_c2patool() {
  local local_bin="$TOOLS_DIR/c2patool-$C2PATOOL_VERSION/c2patool"
  if [[ -x "$local_bin" ]]; then echo "$local_bin"; return; fi
  if command -v c2patool >/dev/null 2>&1; then command -v c2patool; return; fi
  echo "ERROR: c2patool not found. Run: scripts/00_setup_tools.sh" >&2
  exit 1
}

# OpenSSL 3.x.
find_openssl() {
  local candidates=("${OPENSSL:-}" /opt/homebrew/opt/openssl@3/bin/openssl /usr/local/opt/openssl@3/bin/openssl openssl)
  for c in "${candidates[@]}"; do
    [[ -z "$c" ]] && continue
    if command -v "$c" >/dev/null 2>&1 && "$c" version 2>/dev/null | grep -q '^OpenSSL 3'; then
      command -v "$c"; return
    fi
  done
  echo "ERROR: OpenSSL 3.x required (e.g. brew install openssl@3) or set OPENSSL=/path/to/openssl" >&2
  exit 1
}

# ImageMagick 7 (magick) or 6 (convert).
find_magick() {
  if command -v magick >/dev/null 2>&1; then echo "magick"; return; fi
  if command -v convert >/dev/null 2>&1; then echo "convert"; return; fi
  echo "ERROR: ImageMagick (magick/convert) required" >&2
  exit 1
}

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
