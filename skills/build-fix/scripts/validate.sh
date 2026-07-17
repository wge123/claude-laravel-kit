#!/usr/bin/env bash
# Validates a build-fix summary against the contract in ../template.md.
#
# Usage: scripts/validate.sh <path-to-summary.md>
#
# Only needed when a summary is persisted to a file (e.g. an autopilot
# manual-queue note). A summary posted directly in chat doesn't need this.

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-build-fix-summary.md>" >&2
  exit 2
fi

file="$1"

if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file" >&2
  exit 1
fi

fail=0

check_present() {
  local pattern="$1" label="$2"
  if ! grep -qE "$pattern" "$file"; then
    echo "FAIL: missing $label" >&2
    fail=1
  fi
}

check_present '^# Build Fix Summary' "title '# Build Fix Summary'"
check_present '^\*\*Build system:\*\*' "'**Build system:**' field"
check_present '^\*\*Build command:\*\*' "'**Build command:**' field"
check_present '^\*\*Started with:\*\*' "'**Started with:**' field"
check_present '^## Fixed' "'## Fixed' section"
check_present '^## Remaining' "'## Remaining' section"
check_present '^## New errors introduced' "'## New errors introduced' section"
check_present '^## Next steps' "'## Next steps' section"

# A filled-out summary should have no leftover template placeholder comments.
if grep -qE '<!--' "$file"; then
  echo "FAIL: unresolved placeholder comment(s) (<!-- ... -->) still present" >&2
  fail=1
fi

# "New errors introduced" is the regression signal — it must never be blank.
# Extract the section body (lines between the heading and the next heading).
section=$(awk '/^## New errors introduced/{flag=1;next}/^## /{flag=0}flag' "$file" | sed '/^[[:space:]]*$/d')
if [[ -z "$section" ]]; then
  echo "FAIL: '## New errors introduced' section has no content (write 'None.' explicitly)" >&2
  fail=1
fi

if [[ $fail -eq 0 ]]; then
  echo "OK: $file matches build-fix summary template"
fi

exit $fail
