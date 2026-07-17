#!/usr/bin/env bash
# Validate an E2E test report against the templates/test-report.md format.
#
# Usage: scripts/validate.sh <path-to-report.md>
#
# Checks:
#   - file exists and is non-empty
#   - required headers present: Date, Duration, Status
#   - Status value is PASSING or FAILING
#   - Summary line present with Total/Passed/Failed/Flaky/Skipped counts
#   - Failed Tests section, if present, has File/Error for each entry
#   - Artifacts section present
#
# Exit codes: 0 = pass, 1 = validation failure, 2 = usage error

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-report.md>" >&2
  exit 2
fi

report="$1"
errors=0

fail() {
  echo "FAIL: $1" >&2
  errors=$((errors + 1))
}

if [[ ! -f "$report" ]]; then
  echo "FAIL: file not found: $report" >&2
  exit 1
fi

if [[ ! -s "$report" ]]; then
  fail "file is empty"
fi

# Required header fields
grep -qE '^\*\*Date:\*\*' "$report" || fail "missing '**Date:**' header line"
grep -qE '^\*\*Duration:\*\*' "$report" || fail "missing '**Duration:**' header line"
grep -qE '^\*\*Status:\*\*' "$report" || fail "missing '**Status:**' header line"

# Status must be one of the two allowed values
status_line=$(grep -E '^\*\*Status:\*\*' "$report" || true)
if [[ -n "$status_line" ]] && ! echo "$status_line" | grep -qE 'PASSING|FAILING'; then
  fail "Status value must be PASSING or FAILING, got: $status_line"
fi

# Summary section with counts
grep -qE '^## Summary' "$report" || fail "missing '## Summary' section"
grep -qE 'Total:.*Passed:.*Failed:.*Flaky:.*Skipped:' "$report" || \
  fail "Summary line missing Total/Passed/Failed/Flaky/Skipped counts"

# Artifacts section required
grep -qE '^## Artifacts' "$report" || fail "missing '## Artifacts' section"

# If a Failed Tests section exists, each ### entry within it (up to the next
# ## section) needs File and Error lines.
if grep -qE '^## Failed Tests' "$report"; then
  section=$(awk '/^## Failed Tests/{flag=1; next} /^## /{flag=0} flag' "$report")
  failed_count=$(echo "$section" | grep -cE '^### ' || true)
  file_count=$(echo "$section" | grep -cE '^\*\*File:\*\*' || true)
  error_count=$(echo "$section" | grep -cE '^\*\*Error:\*\*' || true)
  if [[ "$file_count" -lt "$failed_count" ]]; then
    fail "Failed Tests section: fewer '**File:**' lines ($file_count) than test entries ($failed_count)"
  fi
  if [[ "$error_count" -lt "$failed_count" ]]; then
    fail "Failed Tests section: fewer '**Error:**' lines ($error_count) than test entries ($failed_count)"
  fi
fi

if [[ "$errors" -gt 0 ]]; then
  echo "$errors validation error(s) in $report" >&2
  exit 1
fi

echo "OK: $report is a valid E2E test report"
exit 0
