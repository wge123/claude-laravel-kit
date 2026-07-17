#!/usr/bin/env bash
# validate.sh — check a prompt-builder response against the required shape.
#
# Usage:
#   scripts/validate.sh <path-to-response.md>
#
# Save the skill's chat output to a file first (e.g. the three ## sections),
# then run this against it. Exits 0 and prints "PASS" lines if every check
# holds; exits 1 and prints "FAIL" lines (one per problem) otherwise.

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <path-to-response.md>" >&2
  exit 2
fi

FILE="$1"
if [[ ! -f "$FILE" ]]; then
  echo "FAIL: file not found: $FILE" >&2
  exit 2
fi

fail=0
note() { echo "FAIL: $1"; fail=1; }
pass() { echo "PASS: $1"; }

# --- 1. required headers present, in order --------------------------------
h1=$(grep -n '^## Recommended approach' "$FILE" | head -1 | cut -d: -f1 || true)
h2=$(grep -n '^## Prompt$' "$FILE" | head -1 | cut -d: -f1 || true)
h3=$(grep -n '^## Why this works' "$FILE" | head -1 | cut -d: -f1 || true)

if [[ -z "$h1" ]]; then note "missing '## Recommended approach' header"; fi
if [[ -z "$h2" ]]; then note "missing '## Prompt' header"; fi
if [[ -z "$h3" ]]; then note "missing '## Why this works' header"; fi

if [[ -n "$h1" && -n "$h2" && -n "$h3" ]]; then
  if [[ "$h1" -lt "$h2" && "$h2" -lt "$h3" ]]; then
    pass "the three required sections are present and in order"
  else
    note "sections present but out of order (expect Recommended approach, then Prompt, then Why this works)"
  fi
fi

# --- 2. Prompt section contains a fenced code block ------------------------
if [[ -n "$h2" && -n "$h3" ]]; then
  fence_count=$(sed -n "${h2},${h3}p" "$FILE" | grep -c '^```' || true)
  if [[ "$fence_count" -ge 2 ]]; then
    pass "Prompt section contains a fenced code block"
  else
    note "Prompt section has no closed \`\`\` fence (found $fence_count fence markers, need >= 2)"
  fi
fi

# --- 3. Why this works has 3-5 bullets --------------------------------------
if [[ -n "$h3" ]]; then
  bullets=$(tail -n "+$h3" "$FILE" | tail -n +2 | grep -c '^[[:space:]]*-[[:space:]]' || true)
  if [[ "$bullets" -ge 3 && "$bullets" -le 5 ]]; then
    pass "Why this works has $bullets bullets (3-5 required)"
  else
    note "Why this works has $bullets bullets, need 3-5"
  fi
fi

# --- 4. no padding phrases --------------------------------------------------
padding_hits=$(grep -inE '10x engineer|years of experience|please be thorough|be extremely thorough' "$FILE" || true)
if [[ -z "$padding_hits" ]]; then
  pass "no padding phrases found"
else
  note "padding phrase(s) found:"$'\n'"$padding_hits"
fi

# --- 5. no hardcoded model version names ------------------------------------
model_hits=$(grep -inE 'sonnet [0-9]|opus [0-9]|gpt-[0-9]|gemini [0-9]|claude [0-9]+(\.[0-9]+)?' "$FILE" || true)
if [[ -z "$model_hits" ]]; then
  pass "no hardcoded model version names found"
else
  note "hardcoded model name(s) found (use 'your strongest reasoning model' instead):"$'\n'"$model_hits"
fi

# --- 6. nothing before the first header or after the last section ---------
if [[ -n "$h1" ]]; then
  if [[ "$h1" -le 1 ]]; then
    before=0
  else
    before=$(sed -n "1,$((h1-1))p" "$FILE" | grep -c '[^[:space:]]' || true)
  fi
  if [[ "$before" -eq 0 ]]; then
    pass "no stray content before '## Recommended approach'"
  else
    note "found $before non-blank line(s) before '## Recommended approach' (output must start there)"
  fi
fi

echo "---"
if [[ "$fail" -eq 0 ]]; then
  echo "RESULT: PASS"
  exit 0
else
  echo "RESULT: FAIL"
  exit 1
fi
