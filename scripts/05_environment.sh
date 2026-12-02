#!/usr/bin/env bash
# Records the experimental conditions (tool versions, input checksums, certificate details).
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
OPENSSL="$(find_openssl)"
C2PATOOL="$(find_c2patool)"
echo "# Experimental conditions"
echo
echo "- run date (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "- OS: $(uname -srm)"
echo "- c2patool: $("$C2PATOOL" --version)"
echo "- OpenSSL: $("$OPENSSL" version)"
echo "- ImageMagick: $($(find_magick) -version | head -1)"
echo "- Python: $(python3 --version 2>&1)"
echo
echo "## SHA-256 of input data"
echo
echo '```'
(cd "$ROOT_DIR" && shasum -a 256 data/*.jpg 2>/dev/null)
echo '```'
echo
echo "## Signing certificate"
echo
echo '```'
"$OPENSSL" x509 -in "$CERT_DIR/signer.pem" -noout -subject -issuer -dates -fingerprint -sha256 \
  -ext basicConstraints,keyUsage,extendedKeyUsage
echo '```'
