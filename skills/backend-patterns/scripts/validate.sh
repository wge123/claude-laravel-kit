#!/usr/bin/env bash
# validate.sh — heuristic linter for the backend-patterns anti-patterns
# described in SKILL.md and references/failure-modes-and-decisions.md.
#
# Usage: scripts/validate.sh [path]   (default path: .)
#
# Not a substitute for a real linter/typechecker — this is a fast, zero-dep
# grep-based sweep for the specific mistakes this skill warns against, meant
# to run against a feature you (or Claude) just wrote from template.md.
# Exits 1 if any WARN-level finding is present, 0 otherwise.

set -uo pipefail

TARGET="${1:-.}"

if [ ! -e "$TARGET" ]; then
  echo "error: path not found: $TARGET" >&2
  exit 2
fi

# Only look at JS/TS source, skip build output and deps.
GREP_EXCLUDES=(--include='*.ts' --include='*.tsx' --include='*.js' --include='*.jsx'
  --exclude-dir=node_modules --exclude-dir=dist --exclude-dir=build --exclude-dir=.next)

warn_count=0
info_count=0

warn() { echo "[WARN] $1"; warn_count=$((warn_count + 1)); }
info() { echo "[INFO] $1"; info_count=$((info_count + 1)); }

section() { echo; echo "-- $1 --"; }

# ---------------------------------------------------------------------------
section "select('*') — unbounded column selection"
# ---------------------------------------------------------------------------
hits=$(grep -rnE "\.select\((['\"])\*\1\)" "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
if [ -n "$hits" ]; then
  while IFS= read -r line; do warn "select('*') — name the columns you need: $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
section "N+1 — await inside a for-loop"
# ---------------------------------------------------------------------------
n1_tmp=$(mktemp)
while IFS= read -r file; do
  [ -n "$file" ] || continue
  awk -v fname="$file" '
    /for[ \t]*\(/ { in_for = 1; for_line = NR; brace_depth = 0 }
    in_for {
      if ($0 ~ /await/) {
        print fname ":" NR ": await inside for-loop started at line " for_line " — batch-fetch instead"
        in_for = 0
      }
      n = gsub(/{/, "{"); brace_depth += n
      n = gsub(/}/, "}"); brace_depth -= n
      if (brace_depth <= 0 && NR > for_line) { in_for = 0 }
    }
  ' "$file"
done < <(grep -rlE "for[ \t]*\(" "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null) > "$n1_tmp"
if [ -s "$n1_tmp" ]; then
  while IFS= read -r line; do warn "$line"; done < "$n1_tmp"
else
  echo "none found"
fi
rm -f "$n1_tmp"

# ---------------------------------------------------------------------------
section "Hardcoded secrets in JWT verify/sign"
# ---------------------------------------------------------------------------
hits=$(grep -rnE "jwt\.(verify|sign)\([^)]*,[ \t]*['\"][A-Za-z0-9_\-]{4,}['\"]" "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
if [ -n "$hits" ]; then
  while IFS= read -r line; do warn "literal secret passed to jwt.verify/sign — use process.env: $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
section "Swallowed errors — .catch() that only logs"
# ---------------------------------------------------------------------------
hits=$(grep -rnE "\.catch\([a-zA-Z_]+ ?=> ?console\.(log|error|warn)\([^)]*\)\)" "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
if [ -n "$hits" ]; then
  while IFS= read -r line; do warn "error logged but not rethrown/handled — caller sees success: $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
section "In-memory rate limiter (advisory — breaks multi-instance/serverless)"
# ---------------------------------------------------------------------------
hits=$(grep -rnE "new RateLimiter\(\)" "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
if [ -n "$hits" ]; then
  while IFS= read -r line; do info "in-memory RateLimiter — fine for single-instance, NOT for serverless/multi-instance (see references/failure-modes-and-decisions.md): $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
section "Service layer importing the db client directly"
# ---------------------------------------------------------------------------
found_service_leak=0
while IFS= read -r file; do
  [ -n "$file" ] || continue
  if grep -qE "(from ['\"]@supabase/supabase-js['\"]|createClient\(|from ['\"]\.\./db['\"])" "$file" 2>/dev/null; then
    warn "$file: Service class imports the db client directly — route data access through a repository"
    found_service_leak=1
  fi
done < <(grep -rlE "class [A-Za-z]+Service" "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
[ "$found_service_leak" -eq 0 ] && echo "none found"

# ---------------------------------------------------------------------------
echo
echo "== summary: $warn_count warning(s), $info_count advisory note(s) =="
[ "$warn_count" -gt 0 ] && exit 1
exit 0
