#!/usr/bin/env bash
# Validate a brainstorming handoff prompt against template.md's shape.
#
# Usage: scripts/validate.sh <path-to-handoff.md>
#
# Checks (see template.md / reference.md "Handoff quality bar" for why):
#   - filename follows handoff-<slug>.md convention (warning only)
#   - required sections are present: Objective, Key Decisions Made, Scope,
#     Acceptance Criteria (Constraints and Open Questions are optional —
#     see reference.md on why forcing empty sections is a failure mode)
#   - each required section has non-empty content before the next heading
#   - Scope contains both an In scope and Out of scope line
#
# Exit code 0 = pass (warnings allowed), 1 = fail.

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <path-to-handoff.md>" >&2
  exit 1
fi

file="$1"
fail=0
warn=0

if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

basename_file="$(basename "$file")"
if [[ ! "$basename_file" =~ ^handoff-.+\.md$ ]]; then
  echo "WARN: filename '$basename_file' doesn't match handoff-<slug>.md convention"
  warn=1
fi

# Extract the content of a "## Heading" section up to the next "## " or EOF.
section_body() {
  local heading="$1"
  awk -v h="## $heading" '
    $0 == h { found=1; next }
    found && /^## / { exit }
    found { print }
  ' "$file"
}

check_required_section() {
  local heading="$1"
  if ! grep -qF "## $heading" "$file"; then
    echo "FAIL: missing required section: ## $heading"
    fail=1
    return
  fi
  local body
  body="$(section_body "$heading" | sed '/^[[:space:]]*$/d' | sed '/^<!--/,/-->/d')"
  if [[ -z "$body" ]]; then
    echo "FAIL: section '## $heading' is present but empty"
    fail=1
  fi
}

for heading in "Objective" "Key Decisions Made" "Scope" "Acceptance Criteria"; do
  check_required_section "$heading"
done

if grep -qF "## Scope" "$file"; then
  scope_body="$(section_body "Scope")"
  if ! grep -qi "in scope" <<<"$scope_body"; then
    echo "FAIL: Scope section is missing an 'In scope' line"
    fail=1
  fi
  if ! grep -qi "out of scope" <<<"$scope_body"; then
    echo "FAIL: Scope section is missing an 'Out of scope' line"
    fail=1
  fi
fi

# Placeholder leakage: a filled handoff should have no [bracketed] slots left.
if grep -qE '\[[a-zA-Z][^]]*\]' "$file"; then
  echo "FAIL: unresolved [placeholder] text found — template wasn't fully filled"
  fail=1
fi

if [[ $fail -eq 0 ]]; then
  if [[ $warn -eq 0 ]]; then
    echo "PASS: $file"
  else
    echo "PASS with warnings: $file"
  fi
  exit 0
else
  exit 1
fi
