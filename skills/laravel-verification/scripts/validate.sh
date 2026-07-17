#!/usr/bin/env bash
# laravel-verification: validate a verification report against template.md's contract.
#
# Usage:
#   scripts/validate.sh <report.md>
#
# Checks (all deterministic, no LLM judgment):
#   - Required section headers are present
#   - Summary has a Verdict line with an allowed value
#   - Phase Results table has all 8 phase rows, each with a valid status marker
#   - No leftover [PLACEHOLDER]-style template markers
#   - If a "Failures / Blockers" section exists, it isn't just the "None" placeholder
#     while a phase is marked FAIL (report would be internally inconsistent)
#
# Exit 0 = valid report. Exit 1 = validation failed (see printed reasons).

set -uo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <report.md>" >&2
  exit 1
fi

REPORT="$1"

if [ ! -f "$REPORT" ]; then
  echo "FAIL: file not found: $REPORT" >&2
  exit 1
fi

errors=0

fail() {
  echo "FAIL: $1" >&2
  errors=$((errors + 1))
}

# --- Required section headers -----------------------------------------------
required_headers=(
  "^# Laravel Verification Report"
  "^## Summary"
  "^## Phase Results"
)
for pattern in "${required_headers[@]}"; do
  if ! grep -qE "$pattern" "$REPORT"; then
    fail "missing required section matching /$pattern/"
  fi
done

# --- Verdict line ------------------------------------------------------------
verdict_line=$(grep -E '^\*\*Verdict:\*\*' "$REPORT" || true)
if [ -z "$verdict_line" ]; then
  fail "no '**Verdict:**' line found under Summary"
else
  if ! echo "$verdict_line" | grep -qE 'READY TO DEPLOY|BLOCKED|READY WITH CAVEATS'; then
    fail "Verdict line present but value isn't one of READY TO DEPLOY / BLOCKED / READY WITH CAVEATS: $verdict_line"
  fi
fi

# --- Phase Results table: 8 phases, valid status markers ---------------------
expected_phases=(
  "1\. Environment Checks"
  "1\.5 Composer & Autoload"
  "2\. Linting & Static Analysis"
  "3\. Tests & Coverage"
  "4\. Security & Dependencies"
  "5\. Database & Migrations"
  "6\. Build & Deploy Readiness"
  "7\. Queue & Scheduler"
)
for phase in "${expected_phases[@]}"; do
  row=$(grep -E "\| ${phase} \|" "$REPORT" || true)
  if [ -z "$row" ]; then
    fail "Phase Results table is missing a row for: $(echo "$phase" | sed 's/\\//g')"
    continue
  fi
  if ! echo "$row" | grep -qE 'PASS|FAIL|SKIP|N/A'; then
    fail "row for '$(echo "$phase" | sed 's/\\//g')' has no valid status marker (PASS/FAIL/SKIP/N/A): $row"
  fi
done

# --- No leftover template placeholders ---------------------------------------
if grep -qE '\[PROJECT NAME\]|\[YYYY-MM-DD\]|\[PLACEHOLDER\]|\[PASS/FAIL/SKIP/N/A\]' "$REPORT"; then
  fail "report still contains unfilled template placeholders"
fi

# --- Internal consistency: any FAIL row implies a non-empty Failures section -
if grep -E '\| (PASS|FAIL|SKIP|N/A) \|' "$REPORT" | grep -qE '\bFAIL\b'; then
  blockers_section=$(awk '/^## Failures \/ Blockers/{flag=1; next} /^## /{flag=0} flag' "$REPORT")
  trimmed=$(echo "$blockers_section" | tr -d '[:space:]')
  if [ -z "$trimmed" ] || echo "$blockers_section" | grep -qiE '^\s*none\b' ; then
    fail "at least one phase is marked FAIL but 'Failures / Blockers' section is empty or 'None' — document it or move it to Caveats with rationale"
  fi
fi

if [ "$errors" -gt 0 ]; then
  echo
  echo "$errors check(s) failed." >&2
  exit 1
fi

echo "OK: $REPORT is a valid verification report."
exit 0
