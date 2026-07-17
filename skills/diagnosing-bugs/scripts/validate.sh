#!/usr/bin/env bash
# Validate a diagnosis report (see ../template.md) for structural completeness.
#
# Usage: scripts/validate.sh <path-to-report.md>
#
# Checks (FAIL = exit 1, WARN = printed but doesn't fail the run):
#   - required phase headings all present
#   - no unfilled template placeholders remain (`<lowercase...>` tokens, or
#     the leading instructional HTML comment copied straight from template.md)
#   - Phase 1 shows actual pasted command output (a fenced code block), not
#     just a description
#   - Phase 3 lists 3-5 ranked hypotheses, each with a non-empty hypothesis
#     and prediction cell (not just a blank templated row)
#   - if Status is exactly "fixed" (anchored match — a placeholder like
#     "<in progress | fixed | ...>" does NOT count as fixed):
#       - Phase 5's seam checklist is fully checked, or a "no correct seam"
#         justification is present
#       - Phase 6's cleanup checklist is fully checked
#   Both of the fixed-only checks above are skipped entirely for any other
#   Status (e.g. "in progress") — an unstarted or partial checklist is
#   expected and not itself a finding while work is ongoing.
#
# Compatible with macOS's stock bash 3.2 (no associative arrays, no mapfile).

set -euo pipefail

fail=0
warn=0

die_usage() {
  echo "Usage: $0 <path-to-report.md>" >&2
  exit 2
}

[ $# -eq 1 ] || die_usage
report="$1"

[ -f "$report" ] || { echo "FAIL: file not found: $report" >&2; exit 1; }
[ -s "$report" ] || { echo "FAIL: file is empty: $report" >&2; exit 1; }

fail_check() {
  echo "FAIL: $1"
  fail=1
}

warn_check() {
  echo "WARN: $1"
  warn=1
}

# --- required headings -----------------------------------------------------

required_headings=(
  "# Diagnosis:"
  "## Symptom"
  "## Phase 1"
  "## Phase 2"
  "## Phase 3"
  "## Phase 4"
  "## Phase 5"
  "## Phase 6"
)

for h in "${required_headings[@]}"; do
  if ! grep -q "^${h}" "$report"; then
    fail_check "missing required heading starting with '${h}'"
  fi
done

# Bail early on structural failure — section-slicing below assumes headings exist.
if [ "$fail" -ne 0 ]; then
  echo ""
  echo "1 or more structural checks failed."
  exit 1
fi

# --- helper: extract a section's body (between its heading and the next ## ) ---

section() {
  local start_pat="$1"
  awk -v start="$start_pat" '
    $0 ~ "^" start {found=1; next}
    found && /^## / {exit}
    found {print}
  ' "$report"
}

# --- helper: report content with fenced ```code blocks stripped ------------
# Pasted command/log output legitimately contains stray "<...>"-shaped text
# (stack traces, generics, HTML in a response body); only scan prose for
# leftover template placeholders.

strip_code_fences() {
  awk '
    /^```/ { infence = !infence; next }
    !infence { print }
  ' "$report"
}

# --- unfilled template placeholders -----------------------------------------
# template.md's own convention: every fill-in slot is a literal
# `<lowercase-starting text>` token, and the raw file opens with an
# instructional HTML comment telling the author to delete it before
# shipping. Either one still being present means this is an unedited (or
# partially edited) copy of the template, not a filled report.
#
# Checklist item *labels* (`- [ ] ... <pass/fail>`) are excluded from this
# scan: their bracketed text is template scaffolding describing what the
# checkbox means, not a slot the author fills with prose — an unticked box
# on a not-yet-reached step is expected to keep that label verbatim, and
# that's a normal in-progress state, not an unfilled-report finding.

if grep -q 'Delete this comment block before shipping the report' "$report"; then
  fail_check "template's instructional HTML comment block is still present — this looks like an unedited copy of template.md"
fi

prose="$(strip_code_fences | grep -Ev '^- \[[ x]\]' || true)"
placeholder_hits="$(printf '%s\n' "$prose" | grep -E '<[a-z][^<>]*>' || true)"
if [ -n "$placeholder_hits" ]; then
  example="$(printf '%s\n' "$placeholder_hits" | head -1)"
  fail_check "unfilled template placeholder(s) remain, e.g.: ${example}"
fi

# --- Status: exact match, not substring -------------------------------------
# A placeholder like "**Status:** <in progress | fixed | needs-user-input |
# no-repro>" contains the literal substring "fixed" — a naive `grep -qi
# fixed` on the whole line would misfire on that unfilled placeholder. Match
# only an exact, fully-resolved value.

status_line="$(grep -m1 '^\*\*Status:\*\*' "$report" || true)"
status_value="$(printf '%s' "$status_line" | sed -E 's/^\*\*Status:\*\* *//' | sed -E 's/ *$//')"
status_is_fixed=0
if printf '%s' "$status_value" | grep -qiE '^fixed$'; then
  status_is_fixed=1
fi

# --- Phase 1: pasted output present -----------------------------------------

phase1="$(section "## Phase 1")"
if ! printf '%s\n' "$phase1" | grep -q '```'; then
  warn_check "Phase 1 has no fenced code block — paste the actual command output, not a description of it"
fi

# --- Phase 3: 3-5 ranked hypotheses, each with real content -----------------

phase3="$(section "## Phase 3")"
# Count markdown table data rows (skip header + '---' separator rows).
hyp_rows="$(printf '%s\n' "$phase3" | grep -E '^\| *[0-9]+ *\|' || true)"
hyp_count="$(printf '%s\n' "$hyp_rows" | grep -c . || true)"
hyp_count="${hyp_count:-0}"
if [ "$hyp_count" -lt 3 ] || [ "$hyp_count" -gt 5 ]; then
  fail_check "Phase 3 lists $hyp_count hypotheses — SKILL.md requires 3-5 ranked hypotheses"
fi

empty_cell_rows=0
if [ "$hyp_count" -gt 0 ]; then
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    hyp_cell="$(printf '%s' "$row" | awk -F'|' '{print $3}' | sed -E 's/^ *//;s/ *$//')"
    pred_cell="$(printf '%s' "$row" | awk -F'|' '{print $4}' | sed -E 's/^ *//;s/ *$//')"
    if [ -z "$hyp_cell" ] || [ -z "$pred_cell" ]; then
      empty_cell_rows=$((empty_cell_rows + 1))
    fi
  done <<EOF
$hyp_rows
EOF
fi
if [ "$empty_cell_rows" -gt 0 ]; then
  fail_check "Phase 3 has $empty_cell_rows hypothesis row(s) with a blank hypothesis or prediction cell — table row existing isn't enough, it needs real content"
fi

# --- Phase 5: seam checklist vs "no correct seam" note (fixed reports only) --
# Gated the same way as the Phase 6 check below: an in-progress report is
# expected to have an unchecked seam checklist simply because the fix
# hasn't been attempted yet, even when a real seam is already named in the
# "Regression test seam:" line. That is not a finding — only enforce this
# once Status is exactly "fixed".

phase5="$(section "## Phase 5")"
if [ "$status_is_fixed" -eq 1 ]; then
  if printf '%s\n' "$phase5" | grep -q '^- \[ \] Failing test written'; then
    if ! printf '%s\n' "$phase5" | grep -qi 'no correct seam'; then
      fail_check "Status is 'fixed' but Phase 5 seam checklist is unchecked and no 'No correct seam:' justification is present"
    fi
  fi
fi

# --- Phase 6: cleanup checklist fully checked when Status is fixed ----------

phase6="$(section "## Phase 6")"
if [ "$status_is_fixed" -eq 1 ]; then
  unchecked="$(printf '%s\n' "$phase6" | grep -c '^- \[ \]' || true)"
  if [ "${unchecked:-0}" -gt 0 ]; then
    fail_check "Status is 'fixed' but Phase 6 has $unchecked unchecked cleanup item(s)"
  fi
fi

# --- summary -----------------------------------------------------------------

echo ""
if [ "$fail" -ne 0 ]; then
  echo "Result: FAIL"
  exit 1
elif [ "$warn" -ne 0 ]; then
  echo "Result: PASS (with warnings)"
  exit 0
else
  echo "Result: PASS"
  exit 0
fi
