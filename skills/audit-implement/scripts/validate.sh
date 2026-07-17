#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# validate.sh — checks an audit-implement "Implementation Report" for the
# required sections defined in ../template.md.
#
# The report is normally posted straight into chat, not saved to disk. Use
# this when you DO save a copy (e.g. pasted into a file for review, or a
# future run that persists it) and want a mechanical check that no required
# section got dropped.
#
# Usage:
#   scripts/validate.sh <report-file>
#   pbpaste | scripts/validate.sh -        # read from stdin
# =============================================================================

usage() {
    echo "Usage: $(basename "$0") <report-file>" >&2
    echo "       $(basename "$0") -   (read from stdin)" >&2
}

if [[ $# -ne 1 ]]; then
    usage
    exit 2
fi

INPUT="$1"

if [[ "$INPUT" == "-" ]]; then
    CONTENT="$(cat)"
elif [[ -f "$INPUT" ]]; then
    CONTENT="$(cat "$INPUT")"
else
    echo "ERROR: file not found: $INPUT" >&2
    exit 2
fi

fail=0

check_present() {
    local pattern="$1"
    local label="$2"
    if ! grep -qE "$pattern" <<< "$CONTENT"; then
        echo "MISSING: $label" >&2
        fail=1
    fi
}

check_present '^## Implementation Report'   'heading "## Implementation Report"'
check_present '\*\*Audit type:\*\*'          'field "**Audit type:**"'
check_present '\*\*Groups processed:\*\*'    'field "**Groups processed:**"'
check_present '\*\*Findings implemented:\*\*' 'field "**Findings implemented:**"'
check_present '\*\*Findings skipped:\*\*'    'field "**Findings skipped:**"'
check_present '^### Files Changed'           'section "### Files Changed"'
check_present 'audit-review'                 'handoff pointer to /audit-review'

# Findings implemented/skipped counts should be numeric, not a leftover placeholder
if grep -qE '\*\*Findings implemented:\*\*[[:space:]]*\{\{' <<< "$CONTENT"; then
    echo "UNFILLED: Findings implemented still has a {{PLACEHOLDER}}" >&2
    fail=1
fi
if grep -qE '\*\*Findings skipped:\*\*[[:space:]]*\{\{' <<< "$CONTENT"; then
    echo "UNFILLED: Findings skipped still has a {{PLACEHOLDER}}" >&2
    fail=1
fi

# Catch-all: any remaining {{...}} placeholder means the template wasn't fully filled
if grep -qE '\{\{[A-Za-z0-9_ /.,\-]+\}\}' <<< "$CONTENT"; then
    echo "UNFILLED: one or more {{PLACEHOLDER}} tokens remain" >&2
    fail=1
fi

if [[ $fail -eq 0 ]]; then
    echo "OK: report has all required sections"
    exit 0
else
    exit 1
fi
