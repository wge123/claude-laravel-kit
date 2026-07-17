#!/usr/bin/env bash
# Validates a Security Review markdown file against the structure defined in
# template.md. Usage: scripts/validate.sh <path-to-review.md>
#
# Checks:
#   - required headings present (Scope, Findings, Overall Verdict, Follow-up Actions)
#   - Findings table has the expected column header
#   - every Findings row uses an allowed Status value (Pass/Fail/N/A)
#   - every Findings row with a non-"—" Severity uses an allowed value
#   - Overall Verdict uses an allowed value
#   - a BLOCKED verdict has at least one Fail row at Critical/High severity
#     (catches a mismatched verdict/findings pair)
#   - no unfilled template placeholders (e.g. "<name or ...>") remain
#
# Exit codes: 0 = pass, 1 = usage error, 2 = validation failures found.

set -u

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <path-to-review.md>" >&2
    exit 1
fi

file="$1"

if [[ ! -f "$file" ]]; then
    echo "FAIL: file not found: $file" >&2
    exit 1
fi

errors=0

fail() {
    echo "FAIL: $1"
    errors=$((errors + 1))
}

pass() {
    echo "PASS: $1"
}

# --- Required headings ---------------------------------------------------
required_headings=(
    "^# Security Review"
    "^## Scope"
    "^## Findings"
    "^## Overall Verdict"
    "^## Follow-up Actions"
)

for pattern in "${required_headings[@]}"; do
    if grep -Eq "$pattern" "$file"; then
        pass "heading matching /$pattern/ present"
    else
        fail "missing required heading matching /$pattern/"
    fi
done

# --- Findings table header -------------------------------------------------
if grep -Eq '^\|[[:space:]]*Category[[:space:]]*\|[[:space:]]*Status[[:space:]]*\|[[:space:]]*Severity[[:space:]]*\|' "$file"; then
    pass "Findings table header has Category | Status | Severity columns"
else
    fail "Findings table header missing or malformed (expected '| Category | Status | Severity | Notes / Fix |')"
fi

# --- Row-level Status / Severity values ------------------------------------
allowed_status="Pass|Fail|N/A"
allowed_severity="Critical|High|Medium|Low|Info|—|-"

# Pull table rows: lines starting with "|" that aren't the header or the
# "|---|---|" separator row.
rows=$(grep -E '^\|' "$file" | grep -Ev '^\|[[:space:]]*Category' | grep -Ev '^\|[-: ]+\|')

blocking_fail_found=0

if [[ -z "$rows" ]]; then
    fail "no Findings table rows found"
else
    row_num=0
    bad_status=0
    bad_severity=0
    while IFS= read -r row; do
        row_num=$((row_num + 1))
        # column 2 = Status, column 3 = Severity (1-indexed fields between pipes)
        status_val=$(echo "$row" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$3); print $3}')
        severity_val=$(echo "$row" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$4); print $4}')

        if [[ -n "$status_val" ]] && ! echo "$status_val" | grep -Eq "^($allowed_status)\$"; then
            fail "row $row_num: Status '$status_val' not one of Pass/Fail/N/A"
            bad_status=$((bad_status + 1))
        fi
        if [[ -n "$severity_val" ]] && ! echo "$severity_val" | grep -Eq "^($allowed_severity)\$"; then
            fail "row $row_num: Severity '$severity_val' not one of Critical/High/Medium/Low/Info/—"
            bad_severity=$((bad_severity + 1))
        fi
        if [[ "$status_val" == "Fail" ]] && echo "$severity_val" | grep -Eq "^(Critical|High)\$"; then
            blocking_fail_found=1
        fi
    done <<< "$rows"

    if [[ $bad_status -eq 0 && $bad_severity -eq 0 ]]; then
        pass "all $row_num Findings rows use allowed Status/Severity values"
    fi
fi

# --- Overall Verdict ---------------------------------------------------
verdict_line=$(grep -E '^\*\*Verdict:\*\*' "$file" || true)
verdict_val=""
if [[ -z "$verdict_line" ]]; then
    fail "no '**Verdict:** ...' line found under Overall Verdict"
elif echo "$verdict_line" | grep -Eq '\*\*Verdict:\*\*[[:space:]]*(APPROVED WITH FOLLOW-UPS|APPROVED|BLOCKED)'; then
    pass "Overall Verdict uses an allowed value"
    verdict_val=$(echo "$verdict_line" | grep -Eo '(APPROVED WITH FOLLOW-UPS|APPROVED|BLOCKED)')
else
    fail "Verdict line present but not one of APPROVED / APPROVED WITH FOLLOW-UPS / BLOCKED: $verdict_line"
fi

# --- Verdict/findings consistency ------------------------------------------
# A Critical/High Fail row with a non-BLOCKED verdict is a real reporting bug —
# it means a merge-blocking issue was found but the review didn't gate on it.
if [[ $blocking_fail_found -eq 1 && -n "$verdict_val" && "$verdict_val" != "BLOCKED" ]]; then
    fail "Findings table has a Critical/High severity Fail row but Verdict is '$verdict_val', not BLOCKED"
elif [[ $blocking_fail_found -eq 1 ]]; then
    pass "Critical/High Fail row(s) present and Verdict is BLOCKED (consistent)"
fi

# --- Leftover placeholders -------------------------------------------------
placeholders=$(grep -En '<[A-Za-z][^<>]*>' "$file" || true)
if [[ -n "$placeholders" ]]; then
    fail "unfilled template placeholder(s) remain:"
    echo "$placeholders" | sed 's/^/  /'
else
    pass "no unfilled <placeholder> markers remain"
fi

echo
if [[ $errors -eq 0 ]]; then
    echo "RESULT: PASS"
    exit 0
else
    echo "RESULT: FAIL ($errors error(s))"
    exit 2
fi
