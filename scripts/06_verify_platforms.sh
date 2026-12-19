#!/usr/bin/env bash
# Verify every downloaded platform sample in results/platforms/<platform>/
# using the exact same c2patool trust settings as scripts/04_verify.sh.
#
# Raw outputs go to results/platforms/reports/:
#   <platform>__<stem>.json      c2patool trust JSON output (when a manifest exists)
#   <platform>__<stem>_tree.txt  c2patool --tree output (when a manifest exists)
#   <platform>__<stem>.err.txt   c2patool error output (when no claim is found)
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
C2PATOOL="$(find_c2patool)"

PLATFORMS_DIR="$RESULTS_DIR/platforms"
REPORTS_DIR="$PLATFORMS_DIR/reports"
mkdir -p "$REPORTS_DIR"
rm -f "$REPORTS_DIR"/*.json "$REPORTS_DIR"/*.txt

TRUST=(trust --trust_anchors "$CERT_DIR/trust-anchors.pem" --trust_config "$CONFIG_DIR/trust-config.cfg")

shopt -s nullglob
for platform_dir in "$PLATFORMS_DIR"/*/; do
  platform="$(basename "$platform_dir")"
  [[ "$platform" == "reports" ]] && continue

  for file in "$platform_dir"*; do
    [[ -f "$file" ]] || continue
    base="$(basename "$file")"
    [[ "$base" == .* ]] && continue
    stem="${base%.*}"
    prefix="${platform}__${stem}"

    log "$platform / $base"
    if "$C2PATOOL" "$file" "${TRUST[@]}" > "$REPORTS_DIR/$prefix.json" 2> "$REPORTS_DIR/$prefix.err.txt"; then
      rm -f "$REPORTS_DIR/$prefix.err.txt"
      "$C2PATOOL" "$file" --tree > "$REPORTS_DIR/${prefix}_tree.txt" 2>/dev/null || true
      state="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("validation_state","?"))' "$REPORTS_DIR/$prefix.json")"
      echo "  manifest present: validation_state=$state -> reports/$prefix.json"
    else
      rm -f "$REPORTS_DIR/$prefix.json"
      echo "  no manifest / error: $(tr '\n' ' ' < "$REPORTS_DIR/$prefix.err.txt")"
    fi
  done
done
