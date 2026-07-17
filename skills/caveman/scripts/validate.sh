#!/usr/bin/env bash
# validate.sh — heuristic compliance check for a caveman-mode response.
#
# The skill's "artifact" is chat prose, not a file with fixed sections — so this checks the
# things that ARE deterministic: banned words/characters from SKILL.md's Rules section.
# Save the response text to a file first, then run this against it.
#
# Multi-turn example docs (examples/sample.md) are also supported directly: if the file
# renders the assistant's reply as a blockquote ("> ..."), only those lines are linted —
# headings, "**User:** ..." turns, and italic commentary are not assistant output. A plain
# file with no "> " markers is linted in full, as a single response would be.
#
# Usage: scripts/validate.sh <response-file>

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: validate.sh <response-file>" >&2
  exit 2
fi

file="$1"
if [[ ! -f "$file" ]]; then
  echo "error: no such file: $file" >&2
  exit 2
fi

fail=0
note() { printf 'FAIL: %s\n' "$1"; fail=1; }

# Strip fenced code blocks first — code/commands/error strings are exempt from every prose
# rule below (SKILL.md: "Code blocks unchanged. Errors quoted exact."). Fence markers are
# matched with an optional leading blockquote prefix ("> ```js") too, since multi-turn
# example docs (examples/sample.md) render the assistant's response as a blockquote.
noncode="$(awk '
  /^>?[[:space:]]*```/ { infence = !infence; next }
  infence { next }
  { print }
' "$file")"

# Restrict the prose checks to actual assistant-response text. Multi-turn example docs mark
# the rendered response as a blockquote ("> ..."); headings, "**User:** ..." turns, and
# italic commentary explaining the pattern are not assistant output and must not be linted
# against caveman rules — a simulated user saying "just", or the skill's own doc title using
# the word "caveman", is not the mode leaking. Plain single-response files (this script's
# documented normal usage: save one response, then run this) have no "> " markers at all and
# fall back to checking the whole file, unchanged from before.
if grep -qE '^>' <<<"$noncode"; then
  response="$(grep -E '^>' <<<"$noncode" | sed -E 's/^>[[:space:]]?//')"
else
  response="$noncode"
fi

# Strip inline code spans (backtick pairs). Reads the whole response as one record (RS="\0")
# and gsubs the backtick-delimited spans directly — a regex match, not a line-by-line split,
# so a span broken across lines (`foo\nbar`) is still removed. (An earlier version used
# split($0, a, "`") here, but this awk's split() also breaks on embedded newlines regardless
# of the given separator, silently re-fragmenting multi-line spans — gsub has no such quirk.)
prose="$(awk '
  BEGIN { RS="\0" }
  { s = $0; gsub(/`[^`]*`/, "", s); printf "%s", s }
' <<<"$response")"

# 1. Arrow character banned at every intensity level (measured zero token saving — reference.md).
if grep -qF '→' <<<"$prose"; then
  note "banned arrow character (→) — use a period/fragment instead (see reference.md: Arrows)"
fi

# 2. Self-reference / mode announcement banned (SKILL.md: "No self-reference").
if grep -qEi 'caveman mode|me caveman|as a caveman|\(caveman\)|^caveman:' <<<"$prose"; then
  note "self-reference to the mode found — never announce/name the style"
fi

# 3. Banned filler / hedging words in prose (SKILL.md Rules + reference.md word list — full
#    list, reference.md line 11).
filler='just|really|basically|actually|simply|sure|certainly|of course|happy to|I think|I believe|it seems|kind of|sort of|in order to|please note|please be aware'
if grep -qEiw "$filler" <<<"$prose"; then
  note "filler/hedging word(s) found in prose:"
  grep -Eiow "$filler" <<<"$prose" | sort -u | sed 's/^/    - /'
fi

# 4. Invented abbreviations banned at every level (SKILL.md Rules + reference.md word list,
#    lines 22-25). Real words that happen to be short (DB/API/HTTP/...) are NOT in this list —
#    see the standard-acronym allowlist in reference.md. "auth" is checked case-insensitively:
#    \b won't match inside "OAuth"/"Auth0" (no boundary between the preceding letter/digit and
#    "auth"), so those stay safe.
invented='cfg|impl|req|res|fn|msg|err|val|param|arg|ctx|mgr|svc|auth'
if grep -qEiw "$invented" <<<"$prose"; then
  note "invented abbreviation(s) found — spell the word out:"
  grep -Eiow "$invented" <<<"$prose" | sort -u | sed 's/^/    - /'
fi

# 4b. "db" banned ONLY lowercase (verb/noun replacement for "database") — checked
#     case-sensitively so the standard-acronym "DB" (any case combo other than all-lowercase)
#     is never flagged, per reference.md's explicit lowercase-only carve-out.
if grep -qEw 'db' <<<"$prose"; then
  note "invented abbreviation(s) found — spell the word out:"
  grep -Eow 'db' <<<"$prose" | sort -u | sed 's/^/    - /'
fi

# 5. Decorative emoji, best-effort (small known set — full unicode emoji ranges are unreliable
#    across grep implementations, so this stays a narrow deterministic list, not a hard fail).
decorative='✅|🚀|📌|🔥|✨|👍|🎉|💡|⚠️'
if grep -qE "$decorative" <<<"$prose"; then
  note "decorative emoji found — SKILL.md Rules: no decorative tables/emoji"
fi

if [[ $fail -eq 0 ]]; then
  echo "PASS: $file — no caveman rule violations detected"
  exit 0
fi

echo
echo "See reference.md (word lists) and SKILL.md (Rules) for detail."
exit 1
