#!/usr/bin/env bash
# Validate a repo-study dossier against the required shape (template.md).
#
# Usage: validate.sh <path-to-dossier.md>
#
# Checks:
#   - file exists, non-trivially sized
#   - frontmatter has repo:/studied:/commit: with sane values
#   - all required ## headings present, in any order
#   - Gotchas section has at least one bullet (not left as a placeholder)
#   - reasonable density of file-path citations (backtick-wrapped paths)
#   - Addenda heading, if present, isn't empty
#
# Exit 0 = pass (warnings allowed, printed to stderr). Exit 1 = hard failure.

set -euo pipefail

FILE="${1:-}"
if [[ -z "$FILE" ]]; then
  echo "usage: validate.sh <path-to-dossier.md>" >&2
  exit 1
fi
if [[ ! -f "$FILE" ]]; then
  echo "FAIL: file not found: $FILE" >&2
  exit 1
fi

fail=0
warn() { echo "WARN: $1" >&2; }
err()  { echo "FAIL: $1" >&2; fail=1; }

# --- frontmatter ---
front="$(awk '/^---$/{c++; next} c==1{print} c>=2{exit}' "$FILE")"
if [[ -z "$front" ]]; then
  err "no YAML frontmatter block found (expected --- ... --- at top of file)"
else
  echo "$front" | grep -qE '^repo: .+/.+' || err "frontmatter missing 'repo: <owner>/<repo>'"
  echo "$front" | grep -qE '^studied: [0-9]{4}-[0-9]{2}-[0-9]{2}' || err "frontmatter missing 'studied: YYYY-MM-DD'"
  echo "$front" | grep -qE '^commit: [0-9a-f]{6,}' || err "frontmatter missing 'commit: <short sha>'"
fi

# --- required headings ---
required_headings=(
  "## What it is"
  "## Architecture"
  "## Subsystem map"
  "## Domain model"
  "## Extension points"
  "## How it's tested and built"
  "## Gotchas"
  "## Open questions"
)
for h in "${required_headings[@]}"; do
  grep -qF "$h" "$FILE" || err "missing required heading starting with: '$h'"
done

grep -qE '^# .+— Study Dossier' "$FILE" || warn "top-level title doesn't match '# <Project> — Study Dossier'"

# --- gotchas section non-empty ---
# Accept either "- " bullets (template.md's default) or bold-lead paragraphs
# (**Claim.** detail...) — both are conventions seen in real dossiers; the
# bar is "has real content", not one specific list syntax.
gotchas_body="$(awk '/^## Gotchas/{f=1; next} /^## /{f=0} f' "$FILE")"
if [[ -n "$gotchas_body" ]]; then
  gotchas_chars=$(echo "$gotchas_body" | tr -d '[:space:]' | wc -c | tr -d ' ')
  if [[ "$gotchas_chars" -lt 40 ]]; then
    err "Gotchas section has almost no content (looks like an unfilled template)"
  elif ! echo "$gotchas_body" | grep -qE '^(- |\*\*)'; then
    warn "Gotchas section doesn't use '- ' bullets or '**bold-lead**' paragraphs — check it's not a stray prose block"
  fi
else
  err "Gotchas section is empty"
fi

# --- unfilled template placeholders anywhere ---
# Strip inline-code spans first: a dossier legitimately describing a repo
# that itself uses {{mustache}}-style templating (e.g. `{{args}}` in a
# studied repo's own config) is not an unfilled placeholder.
stripped_for_placeholders="$(sed -E 's/`[^`]*`//g' "$FILE")"
if echo "$stripped_for_placeholders" | grep -qE '\{\{[^}]+\}\}'; then
  err "file still contains unfilled {{placeholder}} tokens (outside of inline code)"
fi

# --- path-citation density (rough proxy for 'cites real paths') ---
path_citations=$(grep -oE '`[A-Za-z0-9_./-]+\.[A-Za-z0-9]+`' "$FILE" | sort -u | wc -l | tr -d ' ')
if [[ "$path_citations" -lt 5 ]]; then
  warn "only $path_citations distinct file-path citations found — dossier may be light on concrete evidence"
fi

# --- Addenda heading, if present, must have content after it ---
# Patch sections are appended as their own '## <topic>' headings (per the
# workflow's patch-agent prompt), not nested under Addenda — so this checks
# for *any* content after the heading line, not just up to the next '##'.
if grep -qE '^## Addenda' "$FILE"; then
  addenda_body="$(awk '/^## Addenda/{f=1; next} f' "$FILE")"
  [[ -n "$(echo "$addenda_body" | tr -d '[:space:]')" ]] || err "'## Addenda' heading present but has no content after it"
fi

# --- filename convention (best-effort, warning only since caller may pass any path) ---
base="$(basename "$FILE")"
if [[ "$base" != *"__"*".md" ]]; then
  warn "filename '$base' doesn't match <owner>__<repo>.md convention"
fi

if [[ "$fail" -eq 0 ]]; then
  echo "PASS: $FILE"
  exit 0
else
  exit 1
fi
