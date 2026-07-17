#!/usr/bin/env bash
# Validates a TDD Cycle Log (see ../template.md) for the required sections and gate
# ordering that tdd-workflow/SKILL.md mandates. Does NOT run your test suite — it only
# checks that the log documents the RED/GREEN evidence trail correctly.
#
# Usage: scripts/validate.sh <path-to-cycle-log.md>

set -euo pipefail

fail() { echo "FAIL: $1"; exit 1; }
warn() { echo "WARN: $1"; }

file="${1:-}"
[[ -n "$file" ]] || fail "usage: validate.sh <path-to-cycle-log.md>"
[[ -f "$file" ]] || fail "no such file: $file"

# 1. Required sections, in the order the TDD workflow requires them.
required_sections=(
  "## User Journey"
  "## Test Cases"
  "## RED Evidence"
  "## Implementation"
  "## GREEN Evidence"
  "## Coverage"
)

prev_line=0
for section in "${required_sections[@]}"; do
  line=$(grep -n -F -m1 "$section" "$file" | cut -d: -f1 || true)
  [[ -n "$line" ]] || fail "missing required section: $section"
  (( line > prev_line )) || fail "section out of order: '$section' must come after the previous required section"
  prev_line=$line
done

# 2. RED Evidence must not be left as the unfilled template placeholder.
red_block=$(awk '/^## RED Evidence/,/^## Implementation/' "$file")
echo "$red_block" | grep -qF 'paste the failing test run output here' \
  && fail "RED Evidence section still has the template placeholder — paste real failing output"
echo "$red_block" | grep -qE '```[[:space:]]*```' \
  && fail "RED Evidence code block is empty"

# 3. GREEN Evidence must not be left as the unfilled template placeholder.
green_block=$(awk '/^## GREEN Evidence/,/^## Refactor|^## Coverage/' "$file")
echo "$green_block" | grep -qF 'paste the passing test run output here' \
  && fail "GREEN Evidence section still has the template placeholder — paste real passing output"
echo "$green_block" | grep -qE '```[[:space:]]*```' \
  && fail "GREEN Evidence code block is empty"

# 4. Coverage section should cite an actual number, and flag anything under 80%.
coverage_block=$(awk '/^## Coverage/,/^## Outstanding|\x27$/' "$file")
if ! echo "$coverage_block" | grep -qE '[0-9]{1,3}%'; then
  warn "Coverage section has no percentage figures — Step 7 expects a real coverage run"
else
  below_threshold=$(echo "$coverage_block" | grep -oE '[0-9]{1,3}%' | tr -d '%' | awk '$1 < 80 {print}' || true)
  [[ -z "$below_threshold" ]] || warn "Coverage section reports a figure under the 80% threshold"
fi

# 5. At least one unchecked Test Case ("- [ ]") should be explained in Outstanding.
if grep -qF -- '- [ ]' "$file" && ! grep -qF '## Outstanding Test Cases' "$file"; then
  warn "unchecked test cases exist but there is no '## Outstanding Test Cases' section explaining them"
fi

echo "PASS: $file has all required TDD Cycle Log sections, in order, with non-placeholder RED/GREEN evidence."
