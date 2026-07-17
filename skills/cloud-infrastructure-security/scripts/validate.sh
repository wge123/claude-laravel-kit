#!/usr/bin/env bash
# Validate a Cloud Infrastructure Security Review report against template.md's structure.
#
# Usage: scripts/validate.sh <path-to-review.md>
#
# Checks:
#   - file exists and is non-empty
#   - all 7 checklist sections + Pre-Deployment Checklist + Findings Summary Table present
#   - Overall Risk Rating and Deployment Recommendation fields present and use allowed values
#   - every finding line uses a valid [Severity] tag
#   - every checkbox line uses well-formed "- [ ]" / "- [x]" syntax
#   - no leftover <placeholder> tokens from template.md
#
# Exit codes: 0 = pass, 1 = validation errors found, 2 = usage error.

set -uo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-review.md>" >&2
  exit 2
fi

file="$1"
errors=0

fail() {
  echo "FAIL: $1"
  errors=$((errors + 1))
}

pass() {
  echo "PASS: $1"
}

if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

if [[ ! -s "$file" ]]; then
  echo "FAIL: file is empty: $file"
  exit 1
fi

# --- Required section headers -----------------------------------------
required_sections=(
  "^## 1\. IAM & Access Control"
  "^## 2\. Secrets Management"
  "^## 3\. Network Security"
  "^## 4\. Logging & Monitoring"
  "^## 5\. CI/CD Pipeline Security"
  "^## 6\. Cloudflare & CDN Security"
  "^## 7\. Backup & Disaster Recovery"
  "^## Pre-Deployment Checklist"
  "^## Findings Summary Table"
)

for pattern in "${required_sections[@]}"; do
  if grep -qE "$pattern" "$file"; then
    pass "section present: ${pattern#^## }"
  else
    fail "missing required section matching: ${pattern#^## }"
  fi
done

# --- Overall Risk Rating / Deployment Recommendation --------------------
valid_risk="Critical|High|Medium|Low"
if grep -qE "^\*\*Overall Risk Rating:\*\* (${valid_risk})\b" "$file"; then
  pass "Overall Risk Rating present with a valid value"
else
  fail "Overall Risk Rating missing or not one of: Critical, High, Medium, Low"
fi

valid_rec="Block until Critical/High findings fixed|Block until Critical/High fixed|Block|Proceed with tracked follow-ups|Proceed"
if grep -qE "^\*\*Deployment Recommendation:\*\* (${valid_rec})\b" "$file"; then
  pass "Deployment Recommendation present with a valid value"
else
  fail "Deployment Recommendation missing or not one of: Block, Block until Critical/High fixed, Proceed with tracked follow-ups, Proceed"
fi

# --- Finding severity tags ----------------------------------------------
# Any line starting "- **[" is a finding line; its bracketed tag must be a valid severity.
valid_severity="Critical|High|Medium|Low|Informational"
bad_severity=0
while IFS= read -r line; do
  if [[ "$line" =~ ^-\ \*\*\[([A-Za-z]+)\] ]]; then
    sev="${BASH_REMATCH[1]}"
    if ! [[ "$sev" =~ ^(${valid_severity})$ ]]; then
      fail "invalid severity tag '[$sev]' in line: $line"
      bad_severity=$((bad_severity + 1))
    fi
  fi
done < "$file"
[[ $bad_severity -eq 0 ]] && pass "all finding severity tags are valid"

# --- Checkbox well-formedness -------------------------------------------
malformed_checkboxes=$(grep -nE '^\s*-\s*\[[^ xX]\]' "$file" || true)
if [[ -n "$malformed_checkboxes" ]]; then
  fail "malformed checkbox syntax (must be '- [ ]' or '- [x]'):"
  echo "$malformed_checkboxes"
else
  pass "all checkboxes use well-formed '- [ ]' / '- [x]' syntax"
fi

# --- Leftover template placeholders --------------------------------------
leftover=$(grep -nE '<[A-Za-z][A-Za-z0-9 /_-]*>' "$file" || true)
if [[ -n "$leftover" ]]; then
  fail "unfilled <placeholder> tokens remain:"
  echo "$leftover"
else
  pass "no unfilled <placeholder> tokens"
fi

echo
if [[ $errors -eq 0 ]]; then
  echo "RESULT: PASS — $file conforms to the review structure."
  exit 0
else
  echo "RESULT: FAIL — $errors issue(s) found in $file."
  exit 1
fi
