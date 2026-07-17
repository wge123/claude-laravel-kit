#!/usr/bin/env bash
# =============================================================================
# validate.sh — deterministic checks for audit-global's generated artifacts
# =============================================================================
# Two modes:
#
#   validate.sh report <path/to/*-AUDIT-CONSOLIDATED.md>
#     Checks the final consolidated report has every required section and no
#     leftover {{PLACEHOLDER}} tokens.
#
#   validate.sh plan <code-review-dir> [type]
#     Checks a plan-mode config set (orchestrator script, sections.conf, both
#     prompt files) is complete and internally consistent. If [type] is
#     omitted, validates every {type}-audit.sh found in the directory.
#
# Exit 0 = all checks passed. Exit 1 = at least one check failed (see FAIL
# lines on stdout for detail). Compatible with bash 3.2+ (macOS default).
# =============================================================================
set -euo pipefail

FAILURES=0

pass() { printf "  PASS  %s\n" "$*"; }
fail() { printf "  FAIL  %s\n" "$*"; FAILURES=$((FAILURES + 1)); }

usage() {
    cat <<'EOF'
Usage:
  validate.sh report <path/to/*-AUDIT-CONSOLIDATED.md>
  validate.sh plan <code-review-dir> [type]
EOF
}

# -----------------------------------------------------------------------------
# report mode
# -----------------------------------------------------------------------------
validate_report() {
    local file="$1"

    if [[ ! -f "$file" ]]; then
        fail "report file not found: $file"
        return
    fi
    if [[ ! -s "$file" ]]; then
        fail "report file is empty: $file"
        return
    fi
    pass "report file exists and is non-empty"

    local required_sections=(
        "## Executive Summary"
        "## Group Health Table"
        "## Critical Findings"
        "## Warning Findings"
        "## Suggestion Findings"
        "## Quick Wins"
        "## Systemic Patterns"
        "## Recommendations"
    )
    for section in "${required_sections[@]}"; do
        if grep -qF "$section" "$file"; then
            pass "has section: $section"
        else
            fail "missing required section: $section"
        fi
    done

    for field in "Groups audited" "Total findings" "Overall health grade"; do
        if grep -qF "$field" "$file"; then
            pass "Executive Summary has field: $field"
        else
            fail "Executive Summary missing field: $field"
        fi
    done

    if grep -qE '\{\{[A-Z_]+\}\}' "$file"; then
        fail "leftover {{PLACEHOLDER}} tokens found — report wasn't fully generated:"
        grep -noE '\{\{[A-Z_]+\}\}' "$file" | sed 's/^/         /'
    else
        pass "no leftover {{PLACEHOLDER}} tokens"
    fi
}

# -----------------------------------------------------------------------------
# plan mode — checks one {type}-audit.sh config set
# -----------------------------------------------------------------------------
# Each generated file type allows a specific runtime-filled placeholder set
# (substituted by the orchestrator at execution time, not at generation time —
# see reference.md §1). Anything outside that allowlist must be resolved
# before the config is considered complete.
check_placeholders() {
    local file="$1"
    shift
    local allowed=("$@")

    local found
    found=$(grep -oE '\{\{[A-Z_]+\}\}' "$file" 2>/dev/null | sort -u || true)
    [[ -z "$found" ]] && { pass "$(basename "$file"): no unresolved placeholders"; return; }

    local bad=""
    while IFS= read -r token; do
        [[ -z "$token" ]] && continue
        local ok=false
        for a in "${allowed[@]}"; do
            [[ "$token" == "{{$a}}" ]] && ok=true
        done
        $ok || bad="${bad}${token} "
    done <<< "$found"

    if [[ -n "$bad" ]]; then
        fail "$(basename "$file"): unresolved placeholder(s): $bad"
    else
        pass "$(basename "$file"): only runtime-filled placeholders remain ($(printf '%s ' "${allowed[@]}"))"
    fi
}

validate_type() {
    local dir="$1"
    local type="$2"
    local project_root
    project_root="$(cd "$dir/.." && pwd)"

    local script="$dir/${type}-audit.sh"
    local conf="$dir/${type}-audit-sections.conf"
    local review_prompt="$dir/prompts/review_${type}-expert.md"
    local consolidate_prompt="$dir/prompts/${type}-audit-consolidate.md"

    header_printed=false
    printf "\n=== %s ===\n" "$type"

    if [[ -f "$script" ]]; then
        pass "orchestrator script exists: $(basename "$script")"
        [[ -x "$script" ]] && pass "orchestrator script is executable" \
                            || fail "orchestrator script is not executable — run: chmod +x $script"
        check_placeholders "$script" AUDIT_TYPE AUDIT_LABEL BASE_URL SCREENSHOT_PAGES
        # AUDIT_TYPE/AUDIT_LABEL/BASE_URL/SCREENSHOT_PAGES must ALL be resolved in
        # a real script — re-check with an empty allowlist for the ones that must
        # never survive generation.
        if grep -qE '\{\{(AUDIT_TYPE|AUDIT_LABEL)\}\}' "$script"; then
            fail "$(basename "$script"): AUDIT_TYPE/AUDIT_LABEL must be resolved at generation time"
        fi
    else
        fail "orchestrator script not found: $script"
    fi

    if [[ -f "$conf" ]]; then
        pass "sections config exists: $(basename "$conf")"
        local section_count
        section_count=$(grep -cE '^\[.+\]$' "$conf" || true)
        if [[ "$section_count" -gt 0 ]]; then
            pass "sections.conf has $section_count section header(s)"
        else
            fail "sections.conf has no [section] headers"
        fi

        # Every listed file should exist relative to the project root.
        local missing=0
        while IFS= read -r line; do
            line="$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
            [[ -z "$line" || "$line" == \#* || "$line" == \[*\] ]] && continue
            if [[ ! -f "$project_root/$line" ]]; then
                missing=$((missing + 1))
            fi
        done < "$conf"
        if [[ "$missing" -eq 0 ]]; then
            pass "all files listed in sections.conf exist on disk"
        else
            fail "$missing file(s) listed in sections.conf do not exist under $project_root"
        fi
    else
        fail "sections config not found: $conf"
    fi

    if [[ -f "$review_prompt" ]]; then
        pass "review prompt exists: $(basename "$review_prompt")"
        check_placeholders "$review_prompt" SECTION_NAME FILE_LIST
    else
        fail "review prompt not found: $review_prompt"
    fi

    if [[ -f "$consolidate_prompt" ]]; then
        pass "consolidation prompt exists: $(basename "$consolidate_prompt")"
        check_placeholders "$consolidate_prompt" GROUP_COUNT REPORT_LIST
    else
        fail "consolidation prompt not found: $consolidate_prompt"
    fi
}

validate_plan() {
    local dir="$1"
    local type="${2:-}"

    if [[ ! -d "$dir" ]]; then
        fail "code-review directory not found: $dir"
        return
    fi

    if [[ -n "$type" ]]; then
        validate_type "$dir" "$type"
        return
    fi

    local found_any=false
    for script in "$dir"/*-audit.sh; do
        [[ -f "$script" ]] || continue
        found_any=true
        local base
        base="$(basename "$script")"
        validate_type "$dir" "${base%-audit.sh}"
    done
    $found_any || fail "no *-audit.sh files found in $dir — has plan mode run?"
}

# -----------------------------------------------------------------------------
# main
# -----------------------------------------------------------------------------
if [[ $# -lt 1 ]]; then
    usage
    exit 1
fi

case "$1" in
    report)
        [[ $# -lt 2 ]] && { usage; exit 1; }
        validate_report "$2"
        ;;
    plan)
        [[ $# -lt 2 ]] && { usage; exit 1; }
        validate_plan "$2" "${3:-}"
        ;;
    -h|--help)
        usage; exit 0
        ;;
    *)
        usage
        exit 1
        ;;
esac

echo ""
if [[ "$FAILURES" -eq 0 ]]; then
    echo "All checks passed."
    exit 0
else
    echo "$FAILURES check(s) failed."
    exit 1
fi
