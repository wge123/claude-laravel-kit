#!/usr/bin/env bash
# validate.sh — deterministic structural lint for a SKILL.md against the
# principles in writing-great-skills. Not a substitute for the human/agent
# judgment calls (leading words, co-location, relevance) — those need a read,
# not a regex. This catches the mechanical stuff cheaply and consistently.
#
# Usage: scripts/validate.sh <path/to/some-skill/SKILL.md>
#
# Exit code: 0 if no FAILs (WARNs are fine, review them by hand).
#            1 if any FAIL.

set -euo pipefail

FAIL=0
WARN=0

fail() { printf 'FAIL: %s\n' "$1"; FAIL=$((FAIL+1)); }
warn() { printf 'WARN: %s\n' "$1"; WARN=$((WARN+1)); }
pass() { printf 'PASS: %s\n' "$1"; }

target="${1:-}"
if [[ -z "$target" ]]; then
  echo "usage: $0 <path/to/SKILL.md>" >&2
  exit 2
fi
if [[ ! -f "$target" ]]; then
  fail "file not found: $target"
  exit 1
fi

dir="$(cd "$(dirname "$target")" && pwd)"
dirname_base="$(basename "$dir")"

# --- frontmatter block -------------------------------------------------
if ! head -n1 "$target" | grep -q '^---$'; then
  fail "no opening '---' frontmatter delimiter on line 1"
else
  pass "frontmatter opens on line 1"
fi

fm_end=$(awk '/^---$/{c++; if (c==2) {print NR; exit}}' "$target")
if [[ -z "${fm_end:-}" ]]; then
  fail "no closing '---' frontmatter delimiter found"
  fm_end=0
else
  pass "frontmatter closes (line $fm_end)"
fi

frontmatter="$(sed -n "1,${fm_end}p" "$target")"

# --- name: must exist and match directory name --------------------------
name_val="$(printf '%s\n' "$frontmatter" | sed -n 's/^name: *//p' | head -n1)"
if [[ -z "$name_val" ]]; then
  fail "frontmatter missing 'name:' field"
elif [[ "$name_val" != "$dirname_base" ]]; then
  fail "name '$name_val' does not match directory '$dirname_base'"
else
  pass "name matches directory ($name_val)"
fi

# --- invocation: description xor disable-model-invocation ---------------
has_description=false
has_disable=false
printf '%s\n' "$frontmatter" | grep -q '^description:' && has_description=true
printf '%s\n' "$frontmatter" | grep -q '^disable-model-invocation: *true' && has_disable=true

if ! $has_description && ! $has_disable; then
  fail "no 'description:' and no 'disable-model-invocation: true' — skill is unreachable by model AND gives no human-facing summary"
elif $has_description && $has_disable; then
  warn "'description:' present alongside 'disable-model-invocation: true' — fine (it becomes the human-facing summary), but confirm it's stripped of agent trigger phrasing ('Use when the user...')"
else
  pass "invocation choice is explicit"
fi

if $has_description; then
  desc_val="$(printf '%s\n' "$frontmatter" | sed -n 's/^description: *//p' | head -n1)"
  desc_len=${#desc_val}
  if (( desc_len > 400 )); then
    warn "description is $desc_len chars — long descriptions cost context load on every turn; check for synonym-duplicated branches"
  else
    pass "description length reasonable ($desc_len chars)"
  fi
fi

# --- body checks ---------------------------------------------------------
body_lines=$(( $(wc -l < "$target") - fm_end ))
if (( body_lines > 250 )); then
  warn "body is $body_lines lines — sprawl candidate; check whether reference material should be disclosed to a sibling file"
else
  pass "body length OK ($body_lines lines)"
fi

if grep -qi '^#\+ *overview *$' "$target"; then
  warn "an '## Overview' heading exists — usually a no-op if the opening line already states what the skill does"
fi

# Prose only: strip fenced code blocks so `#` comments in bash/python samples
# aren't mistaken for markdown headings, and so "don't"/"never" inside sample
# code isn't counted as skill prose.
prose="$(awk '/^[ \t]*```/{f=!f; next} !f' "$target")"

# `|| true` on each grep: a no-match exits 1, which under `pipefail` would abort
# the whole script instead of reporting a clean pass.
neg_count=$(printf '%s\n' "$prose" | { grep -Eoi "\\b(don't|do not|never|avoid)\\b" || true; } | wc -l | tr -d ' ')
if (( neg_count > 0 )); then
  warn "$neg_count negation word(s) found (don't/do not/never/avoid) — confirm each has a positive target stated alongside it, not a bare prohibition"
else
  pass "no bare negation words found"
fi

# Repeated heading text is a duplication *smell*, not a defect: a flat peer-set
# (e.g. "Verification Steps" under each numbered rule, "Installation" under each
# SDK) is co-location working as intended. Surface it for a human read.
dup_headings=$(printf '%s\n' "$prose" | { grep -E '^#{1,6} ' || true; } | sed 's/^#\+ *//' | sort | uniq -d)
if [[ -n "$dup_headings" ]]; then
  warn "repeated heading text: $(printf '%s' "$dup_headings" | tr '\n' ';' ) — duplication if the sections restate one meaning; fine if it's a peer-set repeating a section per item (co-location)"
else
  pass "no repeated headings"
fi

# --- disclosed reference: if sibling reference files exist, SKILL.md should point to them
for f in GLOSSARY.md reference.md; do
  if [[ -f "$dir/$f" ]] && ! grep -q "$f" "$target"; then
    warn "$f exists in the skill folder but $target never mentions it — an unreachable context pointer"
  fi
done
if [[ -d "$dir/references" ]] && ! grep -q 'references/' "$target"; then
  warn "references/ directory exists but $target never points into it"
fi

echo "---"
echo "$FAIL fail(s), $WARN warning(s)"
(( FAIL == 0 ))
