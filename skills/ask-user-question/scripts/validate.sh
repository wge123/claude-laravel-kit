#!/usr/bin/env bash
# validate.sh — deterministic structural check for an AskUserQuestion round.
#
# Usage: validate.sh <file.md>
#
# Scans a markdown file (a transcript, a drafted round, or template.md/examples/sample.md
# themselves) for fenced code blocks containing a `questions:` block (see template.md §2), and
# checks each one against the tool's actual constraints:
#   - at most 4 questions per round (per fenced block)
#   - each question has 2-4 options (`label:` lines) before the next `question:`/end of block
#   - each question has a `header:` field, kept short (<=4 words — it's a tab label, not a title)
#
# This can't validate semantic quality (whether the tradeoffs are real, whether the recommendation
# is justified) — only the structural shape the UI enforces. Use it before firing the real tool,
# or to lint a written-up decisions doc for regressions.
#
# Format assumption: one key per line, as in template.md/examples/sample.md (`question:`,
# `header:`, and each `label:` on their own lines). A round crammed onto a single line won't
# parse correctly — that's a fair trade for a dependency-free line-oriented parser.
#
# Exit codes: 0 = no structural violations, 1 = violations found, 2 = usage/input error.

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $(basename "$0") <file.md>" >&2
  exit 2
fi

file="$1"
if [[ ! -f "$file" ]]; then
  echo "error: no such file: $file" >&2
  exit 2
fi

# Pull out fenced code blocks (```...```) that mention `questions:` — each one is treated as one
# AskUserQuestion round. Split with awk (portable across BSD/GNU; csplit's flags differ too much
# between the two to rely on).
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

awk -v dir="$tmpdir" '
  /^```/ {
    if (in_block) { in_block=0; close(out) }
    else { in_block=1; n++; out=dir "/part" n }
    next
  }
  in_block { print > out }
' "$file"

if ! ls "$tmpdir"/part* >/dev/null 2>&1; then
  echo "no fenced code block found in $file — nothing to validate" >&2
  exit 0
fi

fail=0
round=0

for part in "$tmpdir"/part*; do
  [[ -f "$part" ]] || continue
  grep -q "questions:" "$part" || continue
  round=$((round + 1))

  q_count=$(grep -c "question:" "$part" || true)
  if [[ "$q_count" -gt 4 ]]; then
    echo "FAIL round $round: $q_count questions (max 4 per AskUserQuestion call)"
    fail=1
  elif [[ "$q_count" -eq 0 ]]; then
    echo "FAIL round $round: 'questions:' block present but no 'question:' entries found"
    fail=1
  fi

  h_count=$(grep -c "header:" "$part" || true)
  if [[ "$h_count" -lt "$q_count" ]]; then
    echo "FAIL round $round: $h_count header(s) for $q_count question(s) — every question needs a header"
    fail=1
  fi

  # Long headers: flag any header value over 4 words.
  while IFS= read -r hline; do
    hval=$(echo "$hline" | sed -E 's/.*header:[[:space:]]*"?([^",]*)"?.*/\1/')
    words=$(echo "$hval" | wc -w | tr -d ' ')
    if [[ "$words" -gt 4 ]]; then
      echo "WARN round $round: header \"$hval\" is $words words — headers are tab labels, keep them short"
    fi
  done < <(grep "header:" "$part" || true)

  # Per-question option counts: split this round's block on its own question: boundaries.
  awk -v round="$round" '
    /question:/ {
      if (seen) {
        if (opts < 2 || opts > 4) { printf("FAIL round %s question %d: %d options (need 2-4)\n", round, qn, opts); fail=1 }
      }
      seen=1; qn++; opts=0; next
    }
    /label:/ { opts++ }
    END {
      if (seen) {
        if (opts < 2 || opts > 4) { printf("FAIL round %s question %d: %d options (need 2-4)\n", round, qn, opts); fail=1 }
      }
      exit fail ? 1 : 0
    }
  ' "$part" || fail=1

  rm -f "$part"
done

if [[ "$round" -eq 0 ]]; then
  echo "no AskUserQuestion-style block found in $file — nothing to validate" >&2
  exit 0
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $round round(s) checked, no structural violations"
fi

exit "$fail"
