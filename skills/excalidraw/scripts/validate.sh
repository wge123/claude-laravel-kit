#!/usr/bin/env bash
# Validate an Excalidraw `elements` JSON array before sending it to create_view.
#
# Usage: scripts/validate.sh <elements.json>
#   <elements.json>  a file containing the JSON array string (no // comments —
#                     strip template.md's JSONC comments first)
#
# Exits 0 if no errors (warnings are non-fatal, printed to stderr).
# Exits 1 on any error.

set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <elements.json>" >&2
  exit 1
fi

FILE="$1"
if [ ! -f "$FILE" ]; then
  echo "ERROR: file not found: $FILE" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq is required (brew install jq)" >&2
  exit 1
fi

errors=0
warnings=0

err()  { echo "ERROR: $1" >&2; errors=$((errors + 1)); }
warn() { echo "WARN: $1" >&2; warnings=$((warnings + 1)); }

# 1. Valid JSON, and top-level must be an array
if ! jq -e '.' "$FILE" >/dev/null 2>&1; then
  err "not valid JSON"
  echo "" >&2
  echo "$errors error(s), $warnings warning(s)" >&2
  exit 1
fi

if [ "$(jq -r 'type' "$FILE")" != "array" ]; then
  err "top level must be a JSON array of elements"
  echo "" >&2
  echo "$errors error(s), $warnings warning(s)" >&2
  exit 1
fi

count=$(jq 'length' "$FILE")
if [ "$count" -eq 0 ]; then
  err "elements array is empty"
fi

# 2. Every element has a "type"
missing_type=$(jq '[.[] | select(has("type") | not)] | length' "$FILE")
[ "$missing_type" -gt 0 ] && err "$missing_type element(s) missing \"type\""

# 3. Drawn (non-pseudo) elements need id, x, y, width, height —
# except "text", which is id, x, y, text, fontSize (no width/height required)
shaped_types='["rectangle","ellipse","diamond","arrow","line"]'
missing_fields=$(jq --argjson t "$shaped_types" \
  '[.[] | select(.type as $ty | $t | index($ty) != null) |
    select((has("id") and has("x") and has("y") and has("width") and has("height")) | not) |
    (.id // "<no id>")] | length' "$FILE")
[ "$missing_fields" -gt 0 ] && err "$missing_fields drawn element(s) missing one of id/x/y/width/height"

missing_text_fields=$(jq \
  '[.[] | select(.type == "text") |
    select((has("id") and has("x") and has("y") and has("text") and has("fontSize")) | not) |
    (.id // "<no id>")] | length' "$FILE")
[ "$missing_text_fields" -gt 0 ] && err "$missing_text_fields text element(s) missing one of id/x/y/text/fontSize"

# arrow/line additionally need "points"
missing_points=$(jq '[.[] | select(.type == "arrow" or .type == "line") | select(has("points") | not) | (.id // "<no id>")] | length' "$FILE")
[ "$missing_points" -gt 0 ] && err "$missing_points arrow/line element(s) missing \"points\""

# 4. Unique ids among elements that declare one
dupe_ids=$(jq -r '[.[] | select(has("id")) | .id] | group_by(.) | map(select(length > 1) | .[0]) | .[]' "$FILE" 2>/dev/null || true)
if [ -n "$dupe_ids" ]; then
  err "duplicate element id(s): $(echo "$dupe_ids" | tr '\n' ' ')"
fi

# 5. cameraUpdate presence + 4:3 ratio + known preset
camera_count=$(jq '[.[] | select(.type == "cameraUpdate")] | length' "$FILE")
if [ "$camera_count" -eq 0 ]; then
  warn "no cameraUpdate element — diagram will use the client's default viewport"
else
  first_type=$(jq -r '.[0].type' "$FILE")
  first_is_bg=$(jq -r '(.[0].type == "rectangle") and ((.[0].width // 0) > 5000)' "$FILE")
  if [ "$first_type" != "cameraUpdate" ] && [ "$first_is_bg" != "true" ]; then
    warn "first element is not a cameraUpdate (or a dark-mode background rect) — camera should lead the content it frames"
  fi

  presets='[[400,300],[600,450],[800,600],[1200,900],[1600,1200]]'
  bad_ratio=0
  non_preset=0
  while IFS=$'\t' read -r w h; do
    # 4:3 ratio check (tolerate integer rounding)
    ratio_ok=$(awk -v w="$w" -v h="$h" 'BEGIN { r = w/h; print (r > 1.32 && r < 1.34) ? "1" : "0" }')
    if [ "$ratio_ok" != "1" ]; then
      bad_ratio=$((bad_ratio + 1))
    fi
    is_preset=$(jq -n --argjson p "$presets" --argjson w "$w" --argjson h "$h" \
      '$p | map(. == [$w,$h]) | any')
    [ "$is_preset" != "true" ] && non_preset=$((non_preset + 1))
  done < <(jq -r '.[] | select(.type == "cameraUpdate") | [.width, .height] | @tsv' "$FILE")

  [ "$bad_ratio" -gt 0 ] && err "$bad_ratio cameraUpdate element(s) not a 4:3 ratio — causes distortion"
  [ "$non_preset" -gt 0 ] && warn "$non_preset cameraUpdate element(s) don't match a recommended preset (400x300/600x450/800x600/1200x900/1600x1200)"
fi

# 6. fontSize floor: 14 anywhere, warn below 16 for body/label text
low_font_hard=$(jq '[.[] | (.fontSize?, .label.fontSize?) | select(. != null and . < 14)] | length' "$FILE")
[ "$low_font_hard" -gt 0 ] && err "$low_font_hard fontSize value(s) below the 14 floor — unreadable at display scale"

low_font_soft=$(jq '[.[] | (.fontSize?, .label.fontSize?) | select(. != null and . >= 14 and . < 16)] | length' "$FILE")
[ "$low_font_soft" -gt 0 ] && warn "$low_font_soft fontSize value(s) between 14-15 — fine only for secondary annotations, not body/labels"

# 7. No emoji in text fields (common emoji blocks). Uses python3 stdlib rather
# than `grep -P` — the system grep on macOS is BSD grep with no PCRE support,
# so a -P unicode range silently no-ops there.
if command -v python3 >/dev/null 2>&1; then
  emoji_hits=$(jq -r '[.[] | (.text?, .label.text?) | select(. != null)] | .[]' "$FILE" \
    | python3 -c '
import sys, re
pattern = re.compile(
    "[\U0001F300-\U0001FAFF\U00002600-\U000027BF]"
)
print(sum(1 for line in sys.stdin if pattern.search(line)))
')
  [ "${emoji_hits:-0}" -gt 0 ] && err "$emoji_hits text field(s) contain emoji — Excalidraw's font won't render them"
else
  warn "python3 not found — skipped emoji check"
fi

# 8. delete pseudo-elements only reference ids seen earlier in the array
# (best-effort: just check the field is a non-empty comma string)
bad_delete=$(jq '[.[] | select(.type == "delete") | select((has("ids") | not) or (.ids | type != "string") or (.ids | length == 0))] | length' "$FILE")
[ "$bad_delete" -gt 0 ] && err "$bad_delete delete element(s) missing a non-empty \"ids\" string"

echo "" >&2
echo "$errors error(s), $warnings warning(s)" >&2
[ "$errors" -eq 0 ] || exit 1
exit 0
