#!/usr/bin/env bash
# validate.sh — deterministic check that a prompt-optimizer output artifact
# matches the required four-section format (see SKILL.md / template.md).
#
# Usage: scripts/validate.sh <file.md>
#   (also accepts stdin: scripts/validate.sh - )
#
# Exits 0 and prints "OK" if all checks pass.
# Exits 1 and lists every failed check otherwise.

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <file.md|->" >&2
  exit 2
fi

if [[ "$1" == "-" ]]; then
  content="$(cat)"
else
  if [[ ! -f "$1" ]]; then
    echo "FAIL: file not found: $1" >&2
    exit 1
  fi
  content="$(cat "$1")"
fi

fail=0
note() { echo "FAIL: $1"; fail=1; }

# 1. The four required headings must all be present, in order.
headings=("## Diagnosis" "## Recommended approach" "## Rewrite" "## What changed and why")
last_pos=0
for h in "${headings[@]}"; do
  # position of first occurrence (byte offset via grep -bo, first match)
  pos="$(printf '%s' "$content" | grep -bo -F "$h" | head -1 | cut -d: -f1 || true)"
  if [[ -z "$pos" ]]; then
    note "missing heading: $h"
    continue
  fi
  if (( pos < last_pos )); then
    note "heading out of order: $h"
  fi
  last_pos="$pos"
done

# 2. Rewrite section must contain a fenced code block.
if ! printf '%s' "$content" | grep -q '^```'; then
  note "no fenced code block found (Rewrite section must be paste-ready in \`\`\`)"
fi

# 3. What changed and why must contain a markdown table (header + separator row).
if ! printf '%s' "$content" | grep -qE '^\| *-+ *\|'; then
  note "no markdown table separator row found (What changed and why must be a table)"
fi

# 4. Recommended approach must be a single line, not the whole section blown out.
approach_block="$(printf '%s' "$content" | awk '/^## Recommended approach/{flag=1;next}/^## /{flag=0}flag')"
approach_nonblank="$(printf '%s' "$approach_block" | grep -c . || true)"
if [[ "$approach_nonblank" -gt 1 ]]; then
  note "Recommended approach section has more than one non-blank line (must be exactly one line)"
fi

# 5. Banned hardcoded model-version strings (anti-pattern: no "Sonnet 4.5" etc).
if printf '%s' "$content" | grep -qiE '\b(sonnet|opus|haiku|gpt|gemini)[ -]?[0-9]'; then
  note "hardcoded model name/version found — say 'your strongest reasoning model' instead"
fi

# 6. If saved to .prompts/, filename should be a slug (lowercase, hyphens, .md).
if [[ "$1" != "-" && "$1" == *".prompts/"* ]]; then
  base="$(basename "$1")"
  if ! [[ "$base" =~ ^[a-z0-9-]+\.md$ ]]; then
    note "saved filename '$base' is not a lowercase-hyphen slug ending in .md"
  fi
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK"
  exit 0
else
  exit 1
fi
