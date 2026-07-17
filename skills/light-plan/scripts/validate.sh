#!/usr/bin/env bash
# Validate a light-plan file against the structure in template.md.
# Read-only — never edits.
#
# Usage: scripts/validate.sh <path-to-plan.md>
#   e.g. scripts/validate.sh .plans/light-plan-crew-assignment.md
#
# Exits 0 with "OK" if all checks pass. Exits 1 and lists every failure
# otherwise (does not stop at the first one, so a single run shows the
# whole punch list).

set -u

fail=0
warn() { echo "FAIL: $1"; fail=1; }

file="${1:-}"
if [[ -z "$file" ]]; then
  echo "Usage: $0 <path-to-plan.md>" >&2
  exit 2
fi
if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

# --- filename + location convention -------------------------------------
base="$(basename "$file")"
if [[ ! "$base" =~ ^light-plan-[a-z0-9]+(-[a-z0-9]+)*\.md$ ]]; then
  warn "filename '$base' should match light-plan-<kebab-slug>.md"
fi
if [[ "$file" != *".plans/"* ]]; then
  warn "file is not under a .plans/ directory — post-flight looks there first"
fi

# --- required top-level sections -----------------------------------------
require_section() {
  local heading="$1"
  grep -qE "^#{1,2} ${heading}" "$file" || warn "missing section: '${heading}'"
}

require_section "Light Plan:"
require_section "Objective"
require_section "Acceptance Criteria"
require_section "Scope"
require_section "Manual Test Hints"

# --- header metadata fields ------------------------------------------------
for field in "Date" "Branch" "Scope"; do
  grep -qE "^\*\*${field}:\*\*" "$file" || warn "missing header field: **${field}:**"
done

# --- acceptance criteria and manual test hints use checkbox / bullet form -
if ! grep -qE "^\s*- \[ \]" "$file"; then
  warn "no '- [ ]' checkbox items found — Acceptance Criteria should be checkboxes"
fi

hints_line=$(grep -n "^## Manual Test Hints" "$file" | head -1 | cut -d: -f1)
if [[ -n "$hints_line" ]]; then
  hint_bullets=$(tail -n "+$((hints_line + 1))" "$file" | grep -cE "^\s*- ")
  if [[ "$hint_bullets" -eq 0 ]]; then
    warn "Manual Test Hints section has no bullet items — post-flight needs these"
  fi
fi

# --- vague acceptance criteria red flags ----------------------------------
if grep -niE "^\s*- \[ \].*(works correctly|the page works|looks good|is done|works fine|handles errors)\s*$" "$file" > /dev/null; then
  warn "vague acceptance criterion found — see reference.md 'Writing testable acceptance criteria'"
fi

# --- length guardrail (SKILL.md: 'if >50 lines, use blueprint instead') --
line_count=$(wc -l < "$file" | tr -d ' ')
if [[ "$line_count" -gt 80 ]]; then
  warn "file is $line_count lines — light plans should stay short; consider blueprint instead"
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $file passes structural validation"
  exit 0
else
  exit 1
fi
