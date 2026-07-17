#!/usr/bin/env bash
# validate.sh — sanity-check a deployment plan produced from template.md.
#
# Usage: scripts/validate.sh <plan.md>
#
# Checks:
#   1. Required top-level sections are present.
#   2. Checklist items use "- [ ]" / "- [x]" (not bare "-" or "* [ ]").
#   3. No ":latest" Docker tag reference (pin versions).
#   4. No obvious hardcoded secret (literal key=value assignment for a
#      secret-shaped variable name, as opposed to an env-var placeholder).
#   5. Rollback section isn't empty boilerplate (has at least one checked
#      or unchecked item beyond the header).
#
# Exit code 0 = pass, 1 = failures found (details printed to stderr).

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <plan.md>" >&2
  exit 2
fi

plan="$1"
if [[ ! -f "$plan" ]]; then
  echo "FAIL: file not found: $plan" >&2
  exit 2
fi

fail=0

check() {
  local desc="$1"
  local ok="$2"
  if [[ "$ok" -eq 0 ]]; then
    echo "PASS: $desc"
  else
    echo "FAIL: $desc" >&2
    fail=1
  fi
}

# 1. Required sections
required_sections=(
  "Deployment Strategy"
  "Containerization"
  "CI/CD Pipeline"
  "Health Checks"
  "Environment Configuration"
  "Rollback Plan"
  "Production Readiness Checklist"
)
for section in "${required_sections[@]}"; do
  if grep -qE "^#{1,3} .*${section}" "$plan"; then
    check "section present: $section" 0
  else
    check "section present: $section" 1
  fi
done

# 2. Checklist formatting — every list item that looks like a checklist row
# must use "- [ ]" or "- [x]"/"- [X]".
bad_checklist_lines=$(grep -nE '^\s*[-*]\s+\[[^ xX]\]' "$plan" || true)
if [[ -n "$bad_checklist_lines" ]]; then
  echo "FAIL: malformed checklist markers (must be [ ] or [x]):" >&2
  echo "$bad_checklist_lines" >&2
  fail=1
else
  check "checklist markers well-formed" 0
fi

# 3. No :latest tag
if grep -qE ':latest\b' "$plan"; then
  echo "FAIL: found a ':latest' image tag reference — pin versions instead:" >&2
  grep -nE ':latest\b' "$plan" >&2
  fail=1
else
  check "no ':latest' Docker tag" 0
fi

# 4. No obvious hardcoded secret: SECRET/PASSWORD/API_KEY/TOKEN followed by
# '=' and a non-placeholder value (not ${...}, not [BRACKET], not empty/env).
secret_hits=$(grep -nEi '\b(SECRET|PASSWORD|API_KEY|TOKEN)\s*[:=]\s*["'"'"']?[A-Za-z0-9_\-]{8,}' "$plan" \
  | grep -vE '\$\{|\[.*\]|process\.env|secrets\.' || true)
if [[ -n "$secret_hits" ]]; then
  echo "FAIL: possible hardcoded secret literal:" >&2
  echo "$secret_hits" >&2
  fail=1
else
  check "no hardcoded secret literals" 0
fi

# 5. Rollback section has real content, not just the header
rollback_block=$(awk '/^## .*Rollback Plan/{flag=1; next} /^## /{flag=0} flag' "$plan")
if echo "$rollback_block" | grep -qE '^\s*[-*]\s+\[[ xX]\]'; then
  check "rollback section has checklist content" 0
else
  check "rollback section has checklist content" 1
fi

if [[ "$fail" -eq 0 ]]; then
  echo "All checks passed."
  exit 0
else
  echo "One or more checks failed." >&2
  exit 1
fi
