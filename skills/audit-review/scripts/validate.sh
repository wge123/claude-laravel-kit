#!/usr/bin/env bash
# Validate a post-implementation-review.md report against the audit-review
# output contract (see ../template.md).
#
# Usage: scripts/validate.sh <path-to-report.md>
#   e.g. scripts/validate.sh code-review/reviews/css-audit/post-implementation-review.md
#
# Exits 0 and prints "OK" if the report satisfies the contract, otherwise
# exits 1 and lists every problem found (doesn't stop at the first one).

set -u

file="${1:-}"
errors=()

if [[ -z "$file" ]]; then
  echo "Usage: $0 <path-to-post-implementation-review.md>" >&2
  exit 2
fi

if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file" >&2
  exit 1
fi

base="$(basename "$file")"
if [[ "$base" != "post-implementation-review.md" ]]; then
  errors+=("filename must be 'post-implementation-review.md', got '$base'")
fi

content="$(cat "$file")"

# Required headers, in order. grep -n so we can report line numbers.
required_headers=(
  "^## Post-Implementation Review$"
  "^\*\*Files changed:\*\*"
  "^\*\*Lines changed:\*\* "
  "^### Redundancies$"
  "^### Consistency Issues$"
  "^### Potential Regressions$"
  "^### Visual Comparison$"
  "^### Verdict$"
)
for pattern in "${required_headers[@]}"; do
  if ! grep -qE "$pattern" "$file"; then
    errors+=("missing required line matching: $pattern")
  fi
done

# No leftover {{PLACEHOLDER}} tokens from the template.
if grep -qE '\{\{[A-Z_0-9]+\}\}' "$file"; then
  bad=$(grep -nE '\{\{[A-Z_0-9]+\}\}' "$file" | head -5)
  errors+=("unfilled template placeholder(s) remain:
$bad")
fi

# Each of the four findings sections must have non-blank body text before
# the next '###' or EOF (catches a header with nothing under it).
for section in "Redundancies" "Consistency Issues" "Potential Regressions" "Visual Comparison"; do
  body=$(awk -v s="### $section" '
    $0 == s { found=1; next }
    found && /^### / { exit }
    found { print }
  ' "$file" | sed '/^[[:space:]]*$/d' | grep -v '^<!--' )
  if [[ -z "$body" ]]; then
    errors+=("section '### $section' has no body content (need findings or an explicit 'None found' / status line)")
  fi
done

# Verdict: exactly one of the three checkboxes must be checked ([x] or [X]).
verdict_block=$(awk '/^### Verdict$/{f=1;next} f' "$file")
checked=$(grep -cE '^\s*-\s*\[[xX]\]' <<<"$verdict_block")
unchecked=$(grep -cE '^\s*-\s*\[ \]' <<<"$verdict_block")
total=$((checked + unchecked))

if [[ "$total" -lt 3 ]]; then
  errors+=("Verdict section must list all 3 checkboxes (Ready to commit / Minor issues / Needs attention), found $total")
fi
if [[ "$checked" -ne 1 ]]; then
  errors+=("Verdict must have exactly one checked box ([x]), found $checked")
fi

if [[ ${#errors[@]} -gt 0 ]]; then
  echo "FAIL: $file" >&2
  for e in "${errors[@]}"; do
    echo "  - $e" >&2
  done
  exit 1
fi

echo "OK: $file"
exit 0
