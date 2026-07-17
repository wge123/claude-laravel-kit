#!/usr/bin/env bash
# validate.sh — grep-based lint for the SQL patterns this skill teaches.
#
# Usage: scripts/validate.sh <file.sql|file.md> [file2 ...]
#
# Deterministic, non-exhaustive checks against SKILL.md's Data Type Quick
# Reference, RLS pattern, and pagination pattern. Warnings are advisory —
# a hit may be justified (note why in the file, see template.md section 2).
# Exit code: 0 = no warnings, 1 = one or more warnings found.
#
# .md files are scanned ONLY inside ```sql fenced code blocks — prose
# discussing "timestamp" or "OFFSET" (e.g. a verification note describing
# what wasn't found) must not trip the checks. Non-fence lines are blanked,
# not removed, so reported line numbers still match the original file.

set -uo pipefail

if [ "$#" -eq 0 ]; then
  echo "Usage: $0 <file.sql|file.md> [file2 ...]" >&2
  exit 2
fi

warnings=0

warn() {
  local file="$1" line="$2" msg="$3" content="$4"
  trimmed="${content#"${content%%[![:space:]]*}"}"
  echo "  ${file}:${line}: ${msg}: ${trimmed}"
  warnings=$((warnings + 1))
}

# For .md input, emit only the contents of ```sql ... ``` fences, with every
# other line blanked (keeps line numbers aligned to the source file). For
# non-.md input, emit the file unchanged.
sql_scan_target() {
  local file="$1"
  case "$file" in
    *.md|*.MD)
      awk '
        BEGIN { infence = 0 }
        /^[[:space:]]*```sql[[:space:]]*$/ { infence = 1; print ""; next }
        /^[[:space:]]*```[[:space:]]*$/ { if (infence) { infence = 0; print ""; next } }
        { print (infence ? $0 : "") }
      ' "$file"
      ;;
    *)
      cat "$file"
      ;;
  esac
}

check_file() {
  local file="$1" scan

  if [ ! -f "$file" ]; then
    echo "  ${file}: not found" >&2
    warnings=$((warnings + 1))
    return
  fi

  scan="$(sql_scan_target "$file")"

  # varchar(n) instead of text
  while IFS=: read -r line content; do
    [ -n "$line" ] && warn "$file" "$line" "varchar(...) found — prefer text (SKILL.md Data Type Quick Reference)" "$content"
  done < <(grep -niE 'varchar\s*\(' <<<"$scan" || true)

  # bare timestamp (not timestamptz / with time zone)
  while IFS=: read -r line content; do
    [ -n "$line" ] && warn "$file" "$line" "timestamp without time zone — prefer timestamptz" "$content"
  done < <(grep -niE '\btimestamp\b(\s+without\s+time\s+zone)?' <<<"$scan" | grep -viE 'timestamptz|timestamp\s+with\s+time\s+zone' || true)

  # float/real near money-shaped column names
  while IFS=: read -r line content; do
    [ -n "$line" ] && warn "$file" "$line" "float/real used for a money-shaped column — prefer numeric(p,s)" "$content"
  done < <(grep -niE '\b(price|amount|total|cost|balance|fee|salary)\w*\s+(float|real|double precision)\b' <<<"$scan" || true)

  # int/serial for an id column
  while IFS=: read -r line content; do
    [ -n "$line" ] && warn "$file" "$line" "int/serial id column — prefer bigint (GENERATED ALWAYS AS IDENTITY)" "$content"
  done < <(grep -niE '\bid\s+(int|integer|serial)\b' <<<"$scan" || true)

  # OFFSET pagination
  while IFS=: read -r line content; do
    [ -n "$line" ] && warn "$file" "$line" "OFFSET pagination — O(n) cost at depth; prefer cursor pagination" "$content"
  done < <(grep -niE '\bOFFSET\b' <<<"$scan" || true)

  # auth.uid() not wrapped in (SELECT ...) inside USING/WITH CHECK
  while IFS=: read -r line content; do
    [ -n "$line" ] && warn "$file" "$line" "auth.uid() not wrapped in (SELECT ...) — re-evaluated per row" "$content"
  done < <(grep -niE '(using|with check)\s*\(.*auth\.uid\(\)' <<<"$scan" | grep -viE '\(select\s+auth\.uid\(\)\)' || true)
}

for f in "$@"; do
  check_file "$f"
done

if [ "$warnings" -gt 0 ]; then
  echo ""
  echo "${warnings} warning(s). Review against SKILL.md / reference.md — a hit may be intentional."
  exit 1
fi

echo "No pattern warnings found."
exit 0
