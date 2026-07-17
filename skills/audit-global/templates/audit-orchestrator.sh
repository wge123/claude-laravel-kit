#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Code Audit Orchestrator (Generic)
# =============================================================================
# Runs parallel Claude Code sessions to audit code quality, then consolidates
# findings into a single actionable report.
#
# Phase 0: Before screenshots (Playwright CLI, if available)
# Phase 1: Group reviews (parallel claude -p sessions)
# Phase 2: Consolidation (merge all group reports)
#
# All paths are derived from the AUDIT_TYPE variable.
# Compatible with bash 3.2+ (macOS default).
# =============================================================================

# ---------------------------------------------------------------------------
# Audit type — set by the generator, identifies all related files
# ---------------------------------------------------------------------------
AUDIT_TYPE="{{AUDIT_TYPE}}"
AUDIT_LABEL="{{AUDIT_LABEL}}"

# ---------------------------------------------------------------------------
# Constants & defaults
# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_FILE="$SCRIPT_DIR/${AUDIT_TYPE}-audit-sections.conf"
REVIEW_PROMPT="$SCRIPT_DIR/prompts/review_${AUDIT_TYPE}-expert.md"
CONSOLIDATE_PROMPT="$SCRIPT_DIR/prompts/${AUDIT_TYPE}-audit-consolidate.md"
OUTPUT_DIR="$SCRIPT_DIR/reviews/${AUDIT_TYPE}-audit"
MAX_PARALLEL=4
MODEL="opus"
DRY_RUN=false
CONSOLIDATE_ONLY=false
SKIP_CONSOLIDATE=true  # Consolidation is opt-in — use --consolidate to enable
SKIP_SCREENSHOTS=false
LIST_ONLY=false
REQUESTED_SECTIONS=()

# Screenshot configuration — set to empty to disable
BASE_URL="{{BASE_URL}}"
SCREENSHOT_PAGES=(
{{SCREENSHOT_PAGES}})

# Section data stored in temp directory (avoids bash 4 associative arrays)
SECTION_DATA_DIR=""
SECTION_NAMES=()

cleanup() {
    if [[ -n "$SECTION_DATA_DIR" && -d "$SECTION_DATA_DIR" ]]; then
        rm -rf "$SECTION_DATA_DIR"
    fi
}
trap cleanup EXIT

# ---------------------------------------------------------------------------
# Color helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
DIM='\033[2m'
NC='\033[0m'

info()    { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
success() { printf "${GREEN}[OK]${NC} %s\n" "$*"; }
warn()    { printf "${YELLOW}[WARN]${NC} %s\n" "$*"; }
error()   { printf "${RED}[ERROR]${NC} %s\n" "$*" >&2; }
header()  { printf "\n${BOLD}${MAGENTA}%s${NC}\n" "$*"; }
step()    { printf "\n${BOLD}${CYAN}━━━ %s ━━━${NC}\n\n" "$*"; }

# ---------------------------------------------------------------------------
# Section data helpers (file-backed key-value store)
# ---------------------------------------------------------------------------
init_section_data() {
    SECTION_DATA_DIR=$(mktemp -d)
}

set_section_files() {
    local name="$1"
    local files="$2"
    echo "$files" > "$SECTION_DATA_DIR/$name"
}

get_section_files() {
    local name="$1"
    cat "$SECTION_DATA_DIR/$name" 2>/dev/null || echo ""
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------
usage() {
    cat <<EOF

${BOLD}${MAGENTA}${AUDIT_LABEL} Audit${NC}

${BOLD}Usage:${NC}
  ./${AUDIT_TYPE}-audit.sh [OPTIONS] [SECTION ...]

${BOLD}Arguments:${NC}
  SECTION ...              Section name(s) to audit (substring match).
                           If omitted, audits all groups.

${BOLD}Options:${NC}
  -n, --max-parallel N     Max concurrent sessions (default: 4)
  -m, --model MODEL        Claude model (default: opus)
  -o, --output DIR         Output directory
      --dry-run            Show plan without executing
      --consolidate-only   Skip group reviews, re-run consolidation only
      --skip-consolidate   Run group reviews only, no consolidation pass
      --skip-screenshots   Skip before-screenshot capture
  -l, --list               List groups and file counts
  -h, --help               Show this help message

${BOLD}Output:${NC}
  reviews/${AUDIT_TYPE}-audit/
    screenshots/before/                           <- pre-audit captures
    group-*.md                                    <- per-group reports
    $(echo "$AUDIT_TYPE" | tr '[:lower:]' '[:upper:]' | tr '-' '_')-AUDIT-CONSOLIDATED.md   <- final deliverable

EOF
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -n|--max-parallel)  MAX_PARALLEL="$2"; shift 2 ;;
            -m|--model)         MODEL="$2"; shift 2 ;;
            -o|--output)        OUTPUT_DIR="$2"; shift 2 ;;
            --dry-run)          DRY_RUN=true; shift ;;
            --consolidate-only) CONSOLIDATE_ONLY=true; shift ;;
            --consolidate)      SKIP_CONSOLIDATE=false; shift ;;
            --skip-consolidate) SKIP_CONSOLIDATE=true; shift ;;
            --skip-screenshots) SKIP_SCREENSHOTS=true; shift ;;
            -l|--list)          LIST_ONLY=true; shift ;;
            -h|--help)          usage; exit 0 ;;
            -*)                 error "Unknown option: $1"; usage; exit 1 ;;
            *)                  REQUESTED_SECTIONS+=("$1"); shift ;;
        esac
    done

    if $CONSOLIDATE_ONLY && $SKIP_CONSOLIDATE; then
        error "Cannot use --consolidate-only and --skip-consolidate together"
        exit 1
    fi
}

# ---------------------------------------------------------------------------
# Config parser
# ---------------------------------------------------------------------------
parse_config() {
    local config_file="$1"
    local current_section=""
    local current_files=""

    if [[ ! -f "$config_file" ]]; then
        error "Config file not found: $config_file"
        exit 1
    fi

    init_section_data

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        [[ -z "$line" || "$line" == \#* ]] && continue

        if [[ "$line" == "["*"]" ]]; then
            if [[ -n "$current_section" ]]; then
                set_section_files "$current_section" "$current_files"
            fi
            current_section="${line#\[}"
            current_section="${current_section%\]}"
            SECTION_NAMES+=("$current_section")
            current_files=""
            continue
        fi

        if [[ -n "$current_section" ]]; then
            if [[ -n "$current_files" ]]; then
                current_files="$current_files"$'\n'"$line"
            else
                current_files="$line"
            fi
        fi
    done < "$config_file"

    if [[ -n "$current_section" ]]; then
        set_section_files "$current_section" "$current_files"
    fi
}

# ---------------------------------------------------------------------------
# File validator
# ---------------------------------------------------------------------------
validate_files() {
    local section_name="$1"
    local files="$2"
    local found=0
    local missing=0

    while IFS= read -r filepath; do
        [[ -z "$filepath" ]] && continue
        if [[ -f "$PROJECT_ROOT/$filepath" ]]; then
            found=$((found + 1))
        else
            warn "  File not found: $filepath (section: $section_name)"
            missing=$((missing + 1))
        fi
    done <<< "$files"

    if [[ $found -eq 0 ]]; then
        error "No files found for section: $section_name — skipping"
        return 1
    fi

    [[ $missing -gt 0 ]] && warn "  $missing file(s) missing in section $section_name ($found found)"
    return 0
}

# ---------------------------------------------------------------------------
# Section matcher
# ---------------------------------------------------------------------------
resolve_sections() {
    RESOLVED_SECTIONS=()

    if [[ ${#REQUESTED_SECTIONS[@]} -eq 0 ]]; then
        RESOLVED_SECTIONS=("${SECTION_NAMES[@]}")
        return
    fi

    local already_added=""
    for req in "${REQUESTED_SECTIONS[@]}"; do
        local matched=false
        for name in "${SECTION_NAMES[@]}"; do
            if [[ "$name" == *"$req"* ]]; then
                if ! echo "$already_added" | grep -qF "|$name|"; then
                    RESOLVED_SECTIONS+=("$name")
                    already_added="${already_added}|$name|"
                fi
                matched=true
            fi
        done
        if ! $matched; then
            error "No section matching '$req'"
            echo "  Available sections:"
            for name in "${SECTION_NAMES[@]}"; do
                echo "    $name"
            done
            exit 1
        fi
    done
}

# ---------------------------------------------------------------------------
# List sections
# ---------------------------------------------------------------------------
list_sections() {
    header "${AUDIT_LABEL} Audit Groups (${#SECTION_NAMES[@]} total)"
    echo ""

    local total_files=0
    for name in "${SECTION_NAMES[@]}"; do
        local files
        files=$(get_section_files "$name")
        local count=0
        local missing=0

        while IFS= read -r f; do
            [[ -z "$f" ]] && continue
            count=$((count + 1))
            [[ ! -f "$PROJECT_ROOT/$f" ]] && missing=$((missing + 1))
        done <<< "$files"

        total_files=$((total_files + count))
        local status_icon="${GREEN}✓${NC}"
        [[ $missing -gt 0 ]] && status_icon="${YELLOW}!${NC}"

        printf "  %b ${CYAN}%-28s${NC} ${DIM}(%2d files)${NC}" "$status_icon" "$name" "$count"
        [[ $missing -gt 0 ]] && printf "  ${YELLOW}%d missing${NC}" "$missing"
        echo ""
    done

    echo ""
    printf "  ${BOLD}Total: %d files across %d groups${NC}\n" "$total_files" "${#SECTION_NAMES[@]}"
    echo ""
}

# ---------------------------------------------------------------------------
# Phase 0: Screenshots
# ---------------------------------------------------------------------------
run_screenshots() {
    local label="$1"
    local screenshot_dir="$OUTPUT_DIR/screenshots/$label"

    if [[ -z "$BASE_URL" || ${#SCREENSHOT_PAGES[@]} -eq 0 ]]; then
        info "No screenshot pages configured — skipping"
        return 0
    fi

    step "Phase 0: $label Screenshots (${#SCREENSHOT_PAGES[@]} pages)"

    if ! command -v playwright-cli &>/dev/null; then
        warn "playwright-cli not found — skipping screenshots"
        return 0
    fi

    mkdir -p "$screenshot_dir"

    if $DRY_RUN; then
        for entry in "${SCREENSHOT_PAGES[@]}"; do
            local name="${entry%%:*}"
            local path="${entry#*:}"
            printf "  ${DIM}[DRY RUN]${NC} ${CYAN}%-24s${NC} %s -> %s/%s.png\n" \
                "$name" "${BASE_URL}${path}" "$screenshot_dir" "$name"
        done
        echo ""
        return 0
    fi

    local captured=0
    local failed=0

    for entry in "${SCREENSHOT_PAGES[@]}"; do
        local name="${entry%%:*}"
        local path="${entry#*:}"
        local url="${BASE_URL}${path}"
        local outfile="$screenshot_dir/${name}.png"

        printf "  Capturing: ${CYAN}%-24s${NC} %s ... " "$name" "$url"

        if playwright-cli open "$url" > /dev/null 2>&1 && \
           sleep 2 && \
           playwright-cli screenshot --full-page "$outfile" > /dev/null 2>&1; then
            printf "${GREEN}OK${NC}\n"
            captured=$((captured + 1))
        else
            printf "${RED}FAILED${NC}\n"
            failed=$((failed + 1))
        fi

        playwright-cli close > /dev/null 2>&1 || true
    done

    echo ""
    if [[ $failed -gt 0 ]]; then
        warn "$label screenshots: $captured captured, $failed failed"
    else
        success "$label screenshots: $captured captured in $screenshot_dir/"
    fi
}

# ---------------------------------------------------------------------------
# Prompt builders
# ---------------------------------------------------------------------------
build_prompt() {
    local section_name="$1"
    local files="$2"

    if [[ ! -f "$REVIEW_PROMPT" ]]; then
        error "Review prompt not found: $REVIEW_PROMPT"
        exit 1
    fi

    local prompt
    prompt=$(<"$REVIEW_PROMPT")

    local file_list=""
    while IFS= read -r filepath; do
        [[ -z "$filepath" ]] && continue
        file_list="${file_list}- \`$filepath\`"$'\n'
    done <<< "$files"

    prompt="${prompt//\{\{SECTION_NAME\}\}/$section_name}"
    prompt="${prompt//\{\{FILE_LIST\}\}/$file_list}"

    echo "$prompt"
}

build_consolidation_prompt() {
    local report_files=("$@")

    if [[ ! -f "$CONSOLIDATE_PROMPT" ]]; then
        error "Consolidation prompt not found: $CONSOLIDATE_PROMPT"
        exit 1
    fi

    local prompt
    prompt=$(<"$CONSOLIDATE_PROMPT")

    local group_count=${#report_files[@]}
    local report_list=""
    for report in "${report_files[@]}"; do
        report_list="${report_list}- \`$report\`"$'\n'
    done

    prompt="${prompt//\{\{GROUP_COUNT\}\}/$group_count}"
    prompt="${prompt//\{\{REPORT_LIST\}\}/$report_list}"

    echo "$prompt"
}

# ---------------------------------------------------------------------------
# Phase 1: Parallel group reviews
# ---------------------------------------------------------------------------
run_group_reviews() {
    local sections=("$@")
    mkdir -p "$OUTPUT_DIR"

    local valid_sections=()
    for section_name in "${sections[@]}"; do
        local files
        files=$(get_section_files "$section_name")
        if validate_files "$section_name" "$files" 2>/dev/null; then
            valid_sections+=("$section_name")
        else
            warn "Skipping $section_name (no files found)"
        fi
    done

    local total=${#valid_sections[@]}
    if [[ $total -eq 0 ]]; then
        error "No valid sections to review"
        exit 1
    fi

    step "Phase 1: Group Reviews ($total groups, max $MAX_PARALLEL concurrent)"

    if $DRY_RUN; then
        for section_name in "${valid_sections[@]}"; do
            local files
            files=$(get_section_files "$section_name")
            local count=0
            while IFS= read -r f; do
                [[ -n "$f" ]] && count=$((count + 1))
            done <<< "$files"

            local outfile="$OUTPUT_DIR/group-${section_name}.md"
            printf "  ${DIM}[DRY RUN]${NC} ${CYAN}%-28s${NC} (%2d files) -> %s\n" \
                "$section_name" "$count" "$outfile"
        done
        echo ""
        info "[DRY RUN] Would run: claude -p --allowedTools 'Read,Glob,Grep' --model $MODEL"
        return 0
    fi

    local pids=""
    local pid_names=""
    local running=0
    local completed=0
    local failed=0
    local start_time
    start_time=$(date +%s)

    local i=0
    while [[ $i -lt $total ]]; do
        local section_name="${valid_sections[$i]}"
        i=$((i + 1))

        while [[ $running -ge $MAX_PARALLEL ]]; do
            local new_pids=""
            local new_names=""
            local old_ifs="$IFS"
            IFS=' '
            local pid_arr=($pids)
            local name_arr=($pid_names)
            IFS="$old_ifs"

            local idx=0
            for pid in "${pid_arr[@]}"; do
                if kill -0 "$pid" 2>/dev/null; then
                    new_pids="$new_pids $pid"
                    new_names="$new_names ${name_arr[$idx]}"
                else
                    wait "$pid" 2>/dev/null
                    local exit_code=$?
                    if [[ $exit_code -eq 0 ]]; then
                        success "Completed: ${name_arr[$idx]}"
                    else
                        error "Failed: ${name_arr[$idx]} (exit code: $exit_code)"
                        failed=$((failed + 1))
                    fi
                    running=$((running - 1))
                    completed=$((completed + 1))
                fi
                idx=$((idx + 1))
            done

            pids="$new_pids"
            pid_names="$new_names"

            [[ $running -ge $MAX_PARALLEL ]] && sleep 2
        done

        local files
        files=$(get_section_files "$section_name")

        local prompt
        prompt=$(build_prompt "$section_name" "$files")

        local outfile="$OUTPUT_DIR/group-${section_name}.md"
        local tmp_prompt
        tmp_prompt=$(mktemp)
        echo "$prompt" > "$tmp_prompt"

        info "Starting: $section_name"

        (
            if cat "$tmp_prompt" | (cd "$PROJECT_ROOT" && claude -p \
                --allowedTools 'Read,Glob,Grep' \
                --output-format text \
                --model "$MODEL") > "$outfile" 2>&1; then
                rm -f "$tmp_prompt"
                exit 0
            else
                rm -f "$tmp_prompt"
                exit 1
            fi
        ) &

        pids="$pids $!"
        pid_names="$pid_names $section_name"
        running=$((running + 1))

        printf "  ${DIM}Progress: %d/%d complete, %d running${NC}\n" "$completed" "$total" "$running"
    done

    info "Waiting for remaining $running reviews ..."
    local old_ifs="$IFS"
    IFS=' '
    local pid_arr=($pids)
    local name_arr=($pid_names)
    IFS="$old_ifs"

    local idx=0
    for pid in "${pid_arr[@]}"; do
        [[ -z "$pid" ]] && continue
        wait "$pid" 2>/dev/null
        local exit_code=$?
        if [[ $exit_code -eq 0 ]]; then
            success "Completed: ${name_arr[$idx]}"
        else
            error "Failed: ${name_arr[$idx]} (exit code: $exit_code)"
            failed=$((failed + 1))
        fi
        completed=$((completed + 1))
        idx=$((idx + 1))
    done

    local end_time
    end_time=$(date +%s)
    local duration=$((end_time - start_time))
    local minutes=$((duration / 60))
    local seconds=$((duration % 60))

    echo ""
    if [[ $failed -gt 0 ]]; then
        warn "Phase 1 complete: $completed/$total groups reviewed ($failed failed) in ${minutes}m ${seconds}s"
    else
        success "Phase 1 complete: $completed groups reviewed in ${minutes}m ${seconds}s"
    fi
    printf "  Output: ${CYAN}%s${NC}\n" "$OUTPUT_DIR/"
}

# ---------------------------------------------------------------------------
# Phase 2: Consolidation
# ---------------------------------------------------------------------------
run_consolidation() {
    step "Phase 2: Consolidation"

    local report_files=()
    for f in "$OUTPUT_DIR"/group-*.md; do
        if [[ -f "$f" && -s "$f" ]]; then
            local rel_path="${f#$PROJECT_ROOT/}"
            report_files+=("$rel_path")
        fi
    done

    local report_count=${#report_files[@]}
    local consolidated_name
    consolidated_name="$(echo "$AUDIT_TYPE" | tr '[:lower:]-' '[:upper:]_')-AUDIT-CONSOLIDATED.md"
    local outfile="$OUTPUT_DIR/$consolidated_name"

    if $DRY_RUN; then
        if [[ $report_count -eq 0 ]]; then
            info "[DRY RUN] No group reports yet (expected — created in Phase 1)"
        else
            echo ""
            info "[DRY RUN] Would consolidate these reports:"
            for report in "${report_files[@]}"; do
                printf "  ${DIM}- %s${NC}\n" "$report"
            done
        fi
        printf "\n  ${DIM}Output: %s${NC}\n" "$outfile"
        info "[DRY RUN] Would run: claude -p --allowedTools 'Read' --model $MODEL"
        return 0
    fi

    if [[ $report_count -eq 0 ]]; then
        error "No group reports found in $OUTPUT_DIR/"
        echo "  Run group reviews first, or check the output directory."
        exit 1
    fi

    info "Consolidating $report_count group reports"

    local prompt
    prompt=$(build_consolidation_prompt "${report_files[@]}")

    local tmp_prompt
    tmp_prompt=$(mktemp)
    echo "$prompt" > "$tmp_prompt"

    local start_time
    start_time=$(date +%s)

    info "Running consolidation pass ..."

    if cat "$tmp_prompt" | (cd "$PROJECT_ROOT" && claude -p \
        --allowedTools 'Read' \
        --output-format text \
        --model "$MODEL") > "$outfile" 2>&1; then
        local end_time
        end_time=$(date +%s)
        local duration=$((end_time - start_time))
        success "Consolidation complete in ${duration}s"
        printf "  Report: ${CYAN}%s${NC}\n" "$outfile"
    else
        local exit_code=$?
        error "Consolidation failed (exit code: $exit_code)"
        warn "Partial output may be in: $outfile"
    fi

    rm -f "$tmp_prompt"
}

# ---------------------------------------------------------------------------
# Preflight
# ---------------------------------------------------------------------------
preflight() {
    if ! command -v claude &>/dev/null; then
        error "Claude Code CLI not found."
        exit 1
    fi

    [[ ! -f "$CONFIG_FILE" ]] && { error "Config file not found: $CONFIG_FILE"; exit 1; }
    [[ ! -f "$REVIEW_PROMPT" ]] && { error "Review prompt not found: $REVIEW_PROMPT"; exit 1; }
    ! $SKIP_CONSOLIDATE && [[ ! -f "$CONSOLIDATE_PROMPT" ]] && { error "Consolidation prompt not found: $CONSOLIDATE_PROMPT"; exit 1; }
    return 0
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
    parse_args "$@"
    parse_config "$CONFIG_FILE"

    [[ ${#SECTION_NAMES[@]} -eq 0 ]] && { error "No sections found in $CONFIG_FILE"; exit 1; }

    if $LIST_ONLY; then
        list_sections
        exit 0
    fi

    preflight
    resolve_sections

    [[ ${#RESOLVED_SECTIONS[@]} -eq 0 ]] && { error "No sections to audit"; exit 1; }

    header "${AUDIT_LABEL} Audit"
    echo ""
    printf "  Groups:       ${CYAN}%d${NC}\n" "${#RESOLVED_SECTIONS[@]}"
    printf "  Parallel:     ${CYAN}%d${NC}\n" "$MAX_PARALLEL"
    printf "  Model:        ${CYAN}%s${NC}\n" "$MODEL"
    printf "  Output:       ${CYAN}%s${NC}\n" "$OUTPUT_DIR"
    $DRY_RUN && printf "  ${YELLOW}DRY RUN MODE${NC}\n"
    if $CONSOLIDATE_ONLY; then
        printf "  Mode:         ${CYAN}consolidation only${NC}\n"
    elif $SKIP_CONSOLIDATE; then
        printf "  Mode:         ${CYAN}group reviews only${NC}\n"
    else
        printf "  Mode:         ${CYAN}full (reviews + consolidation)${NC}\n"
    fi

    local total_start
    total_start=$(date +%s)

    # Phase 0
    if ! $SKIP_SCREENSHOTS && ! $CONSOLIDATE_ONLY; then
        run_screenshots "before"
    elif $SKIP_SCREENSHOTS; then
        echo ""
        info "Skipping screenshots (--skip-screenshots)"
    fi

    # Phase 1
    if ! $CONSOLIDATE_ONLY; then
        run_group_reviews "${RESOLVED_SECTIONS[@]}"
    else
        echo ""
        info "Skipping group reviews (--consolidate-only)"
    fi

    # Phase 2
    if ! $SKIP_CONSOLIDATE; then
        run_consolidation
    else
        echo ""
        info "Skipping consolidation (--skip-consolidate)"
    fi

    # Summary
    local total_end
    total_end=$(date +%s)
    local total_duration=$((total_end - total_start))
    local total_minutes=$((total_duration / 60))
    local total_seconds=$((total_duration % 60))

    echo ""
    printf "${DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"
    header "Audit Complete"
    printf "  Duration: ${CYAN}%dm %ds${NC}\n" "$total_minutes" "$total_seconds"
    printf "  Output:   ${CYAN}%s${NC}\n" "$OUTPUT_DIR/"

    if ! $SKIP_CONSOLIDATE && ! $DRY_RUN; then
        local consolidated_name
        consolidated_name="$(echo "$AUDIT_TYPE" | tr '[:lower:]-' '[:upper:]_')-AUDIT-CONSOLIDATED.md"
        local consolidated="$OUTPUT_DIR/$consolidated_name"
        if [[ -f "$consolidated" && -s "$consolidated" ]]; then
            printf "  Report:   ${GREEN}%s${NC}\n" "$consolidated"
        fi
    fi

    echo ""
    success "Done!"
}

main "$@"
