#!/usr/bin/env bash
# Chain step 3: verify the signed original and the edited file with our trust anchor (Root CA).
# Output goes to results/:
#   S1  signed original
#   S2  edited file with two manifests (+ manifest tree)
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
C2PATOOL="$(find_c2patool)"

SIGNED="${1:-$OUT_DIR/01_signed.jpg}"
EDITED="${2:-$OUT_DIR/02_edited_signed.jpg}"
mkdir -p "$RESULTS_DIR"
rm -f "$RESULTS_DIR"/S*.json "$RESULTS_DIR"/S*.txt

TRUST=(trust --trust_anchors "$CERT_DIR/trust-anchors.pem" --trust_config "$CONFIG_DIR/trust-config.cfg")

log "S1 - signed original"
"$C2PATOOL" "$SIGNED" "${TRUST[@]}" > "$RESULTS_DIR/S1_signed_trusted.json"

log "S2 - edited file with two manifests"
"$C2PATOOL" "$EDITED" "${TRUST[@]}" > "$RESULTS_DIR/S2_edited_trusted.json"
"$C2PATOOL" "$EDITED" --tree > "$RESULTS_DIR/S2_edited_tree.txt"

