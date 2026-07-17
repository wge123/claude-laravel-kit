#!/usr/bin/env bash
# Validate a deep-research report against the structure defined in template.md.
#
# Usage: scripts/validate.sh <path-to-report.md>
#
# Checks (all must pass):
#   1. Title line: "# <Topic>: Research Report"
#   2. Metadata line: "*Generated: ... | Sources: N | Confidence: High|Medium|Low*"
#   3. Required sections present, in order: Executive Summary, at least one
#      numbered theme section ("## 1. ..."), Key Takeaways, Sources, Methodology
#   4. Sources section has at least one numbered entry with a markdown link
#   5. No unfilled template placeholders left behind (e.g. literal "[Topic]")
#
# Exit 0 = pass. Exit 1 = fail, with each failure printed on its own line.

set -u

fail=0
report() { echo "FAIL: $1"; fail=1; }

if [ $# -ne 1 ]; then
  echo "Usage: $0 <path-to-report.md>" >&2
  exit 2
fi

file="$1"

if [ ! -f "$file" ]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

content="$(cat "$file")"

# 1. Title line
if ! grep -qE '^# .+: Research Report[[:space:]]*$' "$file"; then
  report "missing/malformed title line — expected '# <Topic>: Research Report'"
fi

# 2. Metadata line
if ! grep -qE '^\*Generated: .+\| Sources: [0-9]+ \| Confidence: (High|Medium|Low)\*$' "$file"; then
  report "missing/malformed metadata line — expected '*Generated: <date> | Sources: <N> | Confidence: High|Medium|Low*'"
fi

# 3. Required sections, in order
required_sections=("## Executive Summary" "## Key Takeaways" "## Sources" "## Methodology")
last_line=0
for section in "${required_sections[@]}"; do
  line="$(grep -nF "$section" "$file" | head -1 | cut -d: -f1)"
  if [ -z "$line" ]; then
    report "missing section: $section"
  elif [ "$line" -lt "$last_line" ]; then
    report "section out of order: $section"
  else
    last_line="$line"
  fi
done

# At least one numbered theme section ("## 1. ...")
if ! grep -qE '^## [0-9]+\. .+' "$file"; then
  report "missing at least one numbered theme section (e.g. '## 1. [Theme]')"
fi

# 4. Sources section has at least one numbered markdown-link entry
sources_block="$(awk '/^## Sources/{flag=1; next} /^## /{flag=0} flag' "$file")"
if ! echo "$sources_block" | grep -qE '^[0-9]+\. \[.+\]\(.+\)'; then
  report "Sources section has no numbered '1. [Title](url)' entries"
fi

# 5. No leftover unfilled template placeholders
placeholder_hits="$(grep -nE '\[(Topic|Theme|N|M|X|Y|Source Name|Key point|Actionable insight [0-9]|Title|YYYY-MM-DD|High/Medium/Low)\]' "$file" || true)"
if [ -n "$placeholder_hits" ]; then
  report "unfilled template placeholder(s) left in report:"
  echo "$placeholder_hits" | sed 's/^/  /'
fi

if [ "$fail" -eq 0 ]; then
  echo "PASS: $file looks structurally complete"
  exit 0
else
  exit 1
fi
