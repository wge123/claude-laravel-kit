#!/usr/bin/env bash
# validate.sh — check a written exa-search research output against template.md
#
# Usage: scripts/validate.sh <path-to-output.md>
#
# Validates structural requirements only (sections present, citations
# resolve, no leftover placeholders) — it cannot judge whether the content
# is actually correct. Run it on any research write-up produced from
# template.md before handing it back or filing it to the vault.

set -euo pipefail

fail() { echo "FAIL: $1" >&2; exit_code=1; }
warn() { echo "WARN: $1" >&2; }

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-output.md>" >&2
  exit 2
fi

file="$1"
exit_code=0

if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file" >&2
  exit 2
fi

content="$(cat "$file")"

# 1. Title
if ! grep -qE '^# ' "$file"; then
  fail "missing a top-level '# <title>' heading"
fi

# 2. Required sections present
for section in "## Summary" "## Findings" "## Sources"; do
  if ! grep -qF "$section" "$file"; then
    fail "missing required section: $section"
  fi
done

# 3. No leftover template placeholders (HTML comments, <angle-bracket> slots)
if grep -qE '<!--' "$file"; then
  fail "leftover template comment block(s) not removed"
fi
if grep -qE '<[A-Za-z][^>]*>' "$file"; then
  fail "leftover placeholder token(s) like <finding> or <url> not filled in"
fi

# 4. Summary section is non-empty
summary_body="$(awk '/^## Summary/{flag=1; next} /^## /{flag=0} flag' "$file" | sed '/^[[:space:]]*$/d')"
if [[ -z "$summary_body" ]]; then
  fail "'## Summary' section is empty"
fi

# 5. Findings section has at least one bullet with an inline citation link
findings_body="$(awk '/^## Findings/{flag=1; next} /^## /{flag=0} flag' "$file")"
if [[ -z "$(echo "$findings_body" | sed '/^[[:space:]]*$/d')" ]]; then
  fail "'## Findings' section is empty"
elif ! echo "$findings_body" | grep -qE '\[[^]]+\]\([^)]+\)'; then
  fail "'## Findings' has no markdown-link citations — every finding should cite a source"
fi

# 6. Sources section has at least one markdown link
sources_body="$(awk '/^## Sources/{flag=1; next} /^## /{flag=0} flag' "$file")"
if [[ -z "$(echo "$sources_body" | sed '/^[[:space:]]*$/d')" ]]; then
  fail "'## Sources' section is empty"
fi

# 7. Citation integrity: every URL cited in Findings should also appear in Sources
findings_urls="$(echo "$findings_body" | grep -oE '\]\(([^)]+)\)' | sed -E 's/^\]\((.*)\)$/\1/' | sort -u)"
sources_urls="$(echo "$sources_body" | grep -oE '\]\(([^)]+)\)' | sed -E 's/^\]\((.*)\)$/\1/' | sort -u)"
if [[ -n "$findings_urls" ]]; then
  while IFS= read -r url; do
    [[ -z "$url" ]] && continue
    if ! grep -qF "$url" <<< "$sources_urls"; then
      fail "Findings cites a URL not listed in Sources: $url"
    fi
  done <<< "$findings_urls"
fi

if [[ $exit_code -eq 0 ]]; then
  echo "OK: $file passes structural validation"
fi

exit $exit_code
