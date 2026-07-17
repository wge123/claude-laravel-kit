#!/usr/bin/env bash
# Validate a Laravel feature scaffold (migration/model/request/action/controller/resource)
# against the conventions in SKILL.md / template.md / reference.md.
#
# Usage: validate.sh <file-or-dir> [file-or-dir ...]
#   Pass the files you just generated (or a directory containing them).
#   Exits 0 if every check passes, 1 if any hard failure is found.
#
# This is static/grep-based on purpose (no PHP runtime dependency) — it catches
# naming and convention drift, not correctness. It complements, not replaces,
# `laravel-verification`'s lint/static-analysis/test loop.

set -uo pipefail

fail=0
warn=0
checked=0

report_fail() { echo "FAIL: $1"; fail=1; }
report_warn() { echo "WARN: $1"; warn=1; }
report_ok()   { echo "OK:   $1"; }

if [ "$#" -eq 0 ]; then
    echo "Usage: $0 <file-or-dir> [file-or-dir ...]" >&2
    exit 2
fi

# Expand args into a flat list of .php files
files=()
for arg in "$@"; do
    if [ -d "$arg" ]; then
        while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$arg" -type f -name '*.php' -print0)
    elif [ -f "$arg" ]; then
        files+=("$arg")
    else
        report_warn "path not found, skipping: $arg"
    fi
done

if [ "${#files[@]}" -eq 0 ]; then
    echo "No .php files found to check." >&2
    exit 2
fi

for f in "${files[@]}"; do
    base=$(basename "$f")

    case "$base" in
    *_create_*_table.php | *_add_*_table.php | *_update_*_table.php | *_drop_*_table.php)
        checked=$((checked + 1))
        # Filename timestamp: YYYY_MM_DD_HHMMSS_...
        if [[ ! "$base" =~ ^[0-9]{4}_[0-9]{2}_[0-9]{2}_[0-9]{6}_.+\.php$ ]]; then
            report_fail "$f: migration filename must start with YYYY_MM_DD_HHMMSS_"
        else
            report_ok "$f: migration filename timestamp format"
        fi
        grep -q 'function up(' "$f" || report_fail "$f: migration missing up()"
        if grep -q 'function down(' "$f"; then
            body=$(awk '/function down\(/,/^    }/' "$f")
            if [ -z "$(echo "$body" | grep -v 'function down\|^    }\|^$')" ]; then
                report_fail "$f: down() appears empty — must reverse up()"
            else
                report_ok "$f: down() present and non-empty"
            fi
        else
            report_fail "$f: migration missing down()"
        fi
        if grep -qE "foreignId\([^)]*\)->constrained\(" "$f" && ! grep -qE "(cascadeOnDelete|restrictOnDelete|nullOnDelete|onDelete\()" "$f"; then
            report_warn "$f: foreignId()->constrained() without an explicit onDelete behavior"
        fi
        ;;

    *Controller.php)
        checked=$((checked + 1))
        grep -qE "class [A-Za-z]+Controller" "$f" || report_fail "$f: class name must end in Controller"
        grep -q "extends Controller" "$f" || report_warn "$f: does not extend Controller (check base class)"
        if grep -qE "DB::(table|select|statement)\(|::query\(\)|::where\(" "$f"; then
            report_warn "$f: controller appears to query the DB/model directly — move to Action/repository"
        fi
        report_ok "$f: controller checks run"
        ;;

    *Request.php)
        checked=$((checked + 1))
        grep -q "function authorize(): bool" "$f" || report_fail "$f: FormRequest missing authorize(): bool"
        grep -q "function rules(): array" "$f" || report_fail "$f: FormRequest missing rules(): array"
        if grep -qE "function authorize\(\): bool\s*\{\s*return true;\s*\}" "$f"; then
            report_warn "$f: authorize() unconditionally returns true — verify this is intentional"
        fi
        report_ok "$f: form request checks run"
        ;;

    *Action.php)
        checked=$((checked + 1))
        grep -qE "class [A-Za-z]+Action" "$f" || report_fail "$f: class name must end in Action"
        grep -q "function handle(" "$f" || report_fail "$f: Action missing handle() method"
        handle_count=$(grep -cE "public function [a-zA-Z]+\(" "$f")
        if [ "$handle_count" -gt 1 ]; then
            report_warn "$f: Action has more than one public method — should be single-purpose (handle() only)"
        fi
        report_ok "$f: action checks run"
        ;;

    *Resource.php)
        checked=$((checked + 1))
        grep -qE "extends (JsonResource|ResourceCollection)" "$f" || report_fail "$f: must extend JsonResource or ResourceCollection"
        if grep -qE "\\\$this->resource->toArray\\(\\)|\\.\\.\\.\\\$this->" "$f"; then
            report_fail "$f: spreads the underlying model instead of whitelisting fields"
        fi
        report_ok "$f: API resource checks run"
        ;;

    *)
        # Treat anything else under a Models/ path (or extending Model) as a model file.
        if grep -qE "extends Model\b" "$f"; then
            checked=$((checked + 1))
            if grep -qE '\$guarded\s*=\s*\[\s*\]' "$f"; then
                report_fail "$f: \$guarded = [] disables mass-assignment protection"
            elif ! grep -qE '\$fillable\s*=' "$f"; then
                report_warn "$f: no \$fillable found — confirm mass assignment is intentionally locked down"
            else
                report_ok "$f: model mass-assignment check"
            fi
        fi
        ;;
    esac
done

echo "---"
echo "$checked file(s) checked."
if [ "$fail" -ne 0 ]; then
    echo "Result: FAIL"
    exit 1
elif [ "$warn" -ne 0 ]; then
    echo "Result: PASS with warnings"
    exit 0
else
    echo "Result: PASS"
    exit 0
fi
