#!/usr/bin/env bash
# Runs the whole chain: tools -> certificates -> sign -> edit + 2nd manifest -> verify.
#
# Usage:
#   scripts/run_all.sh                 # image from data/original.jpg, output in out/ and results/
#   FRESH_CERTS=1 scripts/run_all.sh   # force new certificates
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
S="$ROOT_DIR/scripts"

bash "$S/00_setup_tools.sh"
if [[ "${FRESH_CERTS:-0}" == "1" ]]; then bash "$S/01_gen_certs.sh" --force; else bash "$S/01_gen_certs.sh"; fi
bash "$S/02_sign_original.sh"
bash "$S/03_edit_and_resign.sh"
bash "$S/04_verify.sh"
bash "$S/05_environment.sh" > "$RESULTS_DIR/ENVIRONMENT.md"
log "Done. Reports: $RESULTS_DIR/"
