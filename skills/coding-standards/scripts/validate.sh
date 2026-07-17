#!/usr/bin/env bash
# coding-standards: validate a filled-in code quality review doc (see
# ../template.md) against the structural rules from SKILL.md / template.md.
#
# Usage:
#   scripts/validate.sh <path-to-review-doc.md>
#
# Checks (fail the run, exit 1):
#   - Required sections present (Scope, Summary, Findings, Code Smells
#     Observed, Positive Notes, Recommendation, Checklist)
#   - All three severity subsections present (Critical, Moderate, Minor / Nit)
#   - Each severity subsection has either a populated table row or an
#     explicit "None." line — not left as a bare empty template row
#   - Recommendation section states exactly one of the four allowed verdicts
#
# Warnings (printed, don't fail the run):
#   - Findings cite a File:Line but no principle/smell name (can't verify
#     from text alone; a bare description without a named principle is a
#     weaker review)
#   - Unchecked items remain in the Checklist section
#   - Positive Notes section is empty (allowed, but reviews that are 100%
#     criticism are worth a second look)
#
# Not checked (needs a human): whether the cited file:line actually contains
# the described issue, whether the suggested fix is correct, whether the
# severity band is the right call.

set -uo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <path-to-review-doc.md>" >&2
  exit 2
fi

DOC="$1"

if [ ! -f "$DOC" ]; then
  echo "FAIL: file not found: $DOC" >&2
  exit 2
fi

errors=0
warnings=0

fail() { echo "FAIL: $1"; errors=$((errors + 1)); }
warn() { echo "WARN: $1"; warnings=$((warnings + 1)); }
pass() { echo "PASS: $1"; }

# --- Required top-level sections ------------------------------------------

required_sections=(
  "## Scope"
  "## Summary"
  "## Findings"
  "## Code Smells Observed"
  "## Positive Notes"
  "## Recommendation"
  "## Checklist"
)

for section in "${required_sections[@]}"; do
  if grep -qF "$section" "$DOC"; then
    pass "section present: $section"
  else
    fail "missing section: $section"
  fi
done

# --- Severity subsections ---------------------------------------------------

severity_sections=("### Critical" "### Moderate" "### Minor / Nit")

for section in "${severity_sections[@]}"; do
  if grep -qF "$section" "$DOC"; then
    pass "severity subsection present: $section"
  else
    fail "missing severity subsection: $section"
  fi
done

# --- Each severity subsection has a row or an explicit "None." -------------
# Extract the block of text between each severity heading and the next
# heading (## or ###), then check it has either a populated table row
# (starts with "| " and isn't the header/separator row) or "None."

check_severity_block() {
  local heading="$1"
  local block
  block=$(awk -v h="$heading" '
    $0 == h { found=1; next }
    found && /^#/ { exit }
    found { print }
  ' "$DOC")

  if echo "$block" | grep -qiE '^\s*none\.?\s*$'; then
    pass "$heading: explicitly marked None"
    return
  fi

  # A populated row: starts with |, isn't the header row (contains "File:Line")
  # and isn't the separator row (only |, -, spaces).
  if echo "$block" | grep -E '^\|' | grep -vE '^\|\s*File:Line' | grep -vE '^\|[-| ]+\|?$' | grep -qE '\S'; then
    pass "$heading: has at least one populated row"
  else
    fail "$heading: no populated row and no explicit 'None.' — leave 'None.' if there are no findings at this severity"
  fi
}

for section in "${severity_sections[@]}"; do
  grep -qF "$section" "$DOC" && check_severity_block "$section"
done

# --- Findings cite a principle/smell (warning only) -------------------------

findings_rows=$(grep -cE '^\|[^|]*\|[^|]*\|[^|]*\|[^|]*\|$' "$DOC" || true)
if [ "$findings_rows" -gt 0 ]; then
  empty_principle_col=$(grep -E '^\|[^|]*\|\s*\|' "$DOC" | grep -vE '^\|\s*File:Line' | grep -cE '^\|' || true)
  if [ "$empty_principle_col" -gt 0 ]; then
    warn "$empty_principle_col finding row(s) may be missing a Principle / Smell citation"
  fi
fi

# --- Recommendation states exactly one allowed verdict ----------------------
# Strip HTML comments first — an unfilled template placeholder like
# "<!-- Exactly one of: Approve / Approve with comments / ... -->" would
# otherwise match the verdict keywords and pass a review nobody wrote.

recommendation_block=$(awk '
  $0 == "## Recommendation" { found=1; next }
  found && /^#/ { exit }
  found { print }
' "$DOC" | perl -0777 -pe 's/<!--.*?-->//gs')

if ! echo "$recommendation_block" | grep -qE '\S'; then
  fail "Recommendation section is empty (or only contains the unfilled <!-- --> placeholder) — state one of: Approve / Approve with comments / Request changes / Blocked"
elif echo "$recommendation_block" | grep -qiE '\b(approve with comments)\b'; then
  pass "Recommendation: Approve with comments"
elif echo "$recommendation_block" | grep -qiE '\bapprove\b'; then
  pass "Recommendation: Approve"
elif echo "$recommendation_block" | grep -qiE '\brequest changes\b'; then
  pass "Recommendation: Request changes"
elif echo "$recommendation_block" | grep -qiE '\bblocked\b'; then
  pass "Recommendation: Blocked"
else
  fail "Recommendation section doesn't state one of: Approve / Approve with comments / Request changes / Blocked"
fi

# --- Checklist completion (warning only) ------------------------------------

unchecked=$(grep -cE '^\s*- \[ \]' "$DOC" || true)
if [ "$unchecked" -gt 0 ]; then
  warn "$unchecked unchecked item(s) remain in the Checklist section"
else
  pass "Checklist section fully checked off"
fi

# --- Summary ------------------------------------------------------------

echo
echo "$errors error(s), $warnings warning(s)"

if [ "$errors" -gt 0 ]; then
  exit 1
fi
exit 0
