#!/usr/bin/env bash
# validate.sh — heuristic linter for the frontend-patterns anti-patterns
# described in SKILL.md and references/failure-modes-and-decisions.md.
#
# Usage: scripts/validate.sh [path]   (default path: .)
#
# Not a substitute for eslint-plugin-react-hooks or a real typechecker — this
# is a fast, zero-dep grep-based sweep for the specific mistakes this skill
# warns against, meant to run against a component you (or Claude) just wrote
# from template.md. Exits 1 if any WARN-level finding is present, 0 otherwise.
#
# Markdown input: if TARGET is a single .md file (e.g. examples/sample.md, or
# template.md itself), fenced code blocks (```...```) are extracted to a temp
# dir of .tsx files and THOSE are scanned — the --include filters below only
# match source extensions, so a .md path handed to grep directly matches zero
# files and silently "passes" with nothing checked. Don't lose that extraction
# step; it's what makes running this against the skill's own bundled .md
# examples mean anything.

set -uo pipefail

TARGET="${1:-.}"

if [ ! -e "$TARGET" ]; then
  echo "error: path not found: $TARGET" >&2
  exit 2
fi

MD_TMP=""
cleanup() { [ -n "$MD_TMP" ] && rm -rf "$MD_TMP"; }
trap cleanup EXIT

if [ -f "$TARGET" ] && [[ "$TARGET" == *.md ]]; then
  MD_TMP=$(mktemp -d)
  awk -v dir="$MD_TMP" '
    /^```/ {
      if (in_block) { in_block = 0; close(outfile); next }
      else { in_block = 1; n++; outfile = dir "/block" n ".tsx"; next }
    }
    in_block { print >> outfile }
  ' "$TARGET"
  block_count=$(find "$MD_TMP" -type f | wc -l | tr -d ' ')
  if [ "$block_count" -eq 0 ]; then
    echo "error: no fenced code blocks found in markdown file: $TARGET" >&2
    exit 2
  fi
  echo "markdown input: extracted $block_count fenced code block(s) from $TARGET into temporary source files"
  TARGET="$MD_TMP"
fi

# Only look at JS/TS/JSX/TSX source, skip build output and deps.
GREP_EXCLUDES=(--include='*.ts' --include='*.tsx' --include='*.js' --include='*.jsx'
  --exclude-dir=node_modules --exclude-dir=dist --exclude-dir=build --exclude-dir=.next)

warn_count=0
info_count=0

warn() { echo "[WARN] $1"; warn_count=$((warn_count + 1)); }
info() { echo "[INFO] $1"; info_count=$((info_count + 1)); }

section() { echo; echo "-- $1 --"; }

# ---------------------------------------------------------------------------
section "Array index used as list key"
# ---------------------------------------------------------------------------
hits=$(grep -rnE 'key=\{(index|i|idx)\}' "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
if [ -n "$hits" ]; then
  while IFS= read -r line; do warn "index used as key — use a stable id instead: $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
section ".map() rendering JSX with no key prop at all"
# ---------------------------------------------------------------------------
map_tmp=$(mktemp)
while IFS= read -r file; do
  [ -n "$file" ] || continue
  awk -v fname="$file" '
    /\.map\(/ { map_line = NR; in_map = 1; brace_depth = 0; saw_key = 0 }
    in_map {
      if ($0 ~ /key=/) saw_key = 1
      n = gsub(/\(/, "("); depth_paren += n
      n = gsub(/\)/, ")"); depth_paren -= n
      if (depth_paren <= 0 && NR > map_line) {
        if (!saw_key && $0 ~ /</) {
          print fname ":" map_line ": .map() renders JSX with no key= prop found before it closes"
        }
        in_map = 0; depth_paren = 0
      }
    }
  ' "$file"
done < <(grep -rlE '\.map\(' "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null) > "$map_tmp"
if [ -s "$map_tmp" ]; then
  while IFS= read -r line; do warn "$line"; done < "$map_tmp"
else
  echo "none found"
fi
rm -f "$map_tmp"

# ---------------------------------------------------------------------------
section "Direct mutation of state (push/splice/sort/reverse on a setState-backed value)"
# ---------------------------------------------------------------------------
hits=$(grep -rnE '\b[a-zA-Z_][a-zA-Z0-9_]*\.(push|splice|sort|reverse|shift|unshift)\(' "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null | grep -v '\.sort(.*)\.slice\|const \|let \|// ')
if [ -n "$hits" ]; then
  while IFS= read -r line; do warn "possible direct mutation — confirm this isn't a useState value (spread/copy before mutating): $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
section "useEffect with no dependency array"
# ---------------------------------------------------------------------------
eff_tmp=$(mktemp)
while IFS= read -r file; do
  [ -n "$file" ] || continue
  awk -v fname="$file" '
    /useEffect\(/ { eff_line = NR; in_eff = 1; depth = 0; saw_deps = 0 }
    in_eff {
      n = gsub(/\(/, "("); depth += n
      n = gsub(/\)/, ")"); depth -= n
      if ($0 ~ /\},[ \t]*\[/ || $0 ~ /\}, \[\]\)/) saw_deps = 1
      if (depth <= 0 && NR > eff_line) {
        if (!saw_deps) print fname ":" eff_line ": useEffect with no [deps] array — runs after every render"
        in_eff = 0; depth = 0
      }
    }
  ' "$file"
done < <(grep -rlE 'useEffect\(' "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null) > "$eff_tmp"
if [ -s "$eff_tmp" ]; then
  while IFS= read -r line; do info "$line — confirm intentional, otherwise add the dependency array"; done < "$eff_tmp"
else
  echo "none found"
fi
rm -f "$eff_tmp"

# ---------------------------------------------------------------------------
section "Inline object/array/function literals passed as props to a memoized component"
# ---------------------------------------------------------------------------
# Advisory only — a real check needs type info. Flags the common shape:
# <SomeMemoComponent ... prop={{ ... }} /> or prop={() => ...} or prop={[...]}
hits=$(grep -rnE '<[A-Z][A-Za-z0-9_]*[^>]*\b[a-zA-Z]+=\{(\{|\[|\(\)|\([a-zA-Z_]* ?=>)' "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
if [ -n "$hits" ]; then
  while IFS= read -r line; do info "inline object/array/function prop — defeats React.memo on the receiving component if it's memoized: $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
section "console.log left in component/hook code"
# ---------------------------------------------------------------------------
hits=$(grep -rnE 'console\.log\(' "${GREP_EXCLUDES[@]}" "$TARGET" 2>/dev/null)
if [ -n "$hits" ]; then
  while IFS= read -r line; do warn "console.log left in: $line"; done <<< "$hits"
else
  echo "none found"
fi

# ---------------------------------------------------------------------------
echo
echo "== summary: $warn_count warning(s), $info_count advisory note(s) =="
[ "$warn_count" -gt 0 ] && exit 1
exit 0
