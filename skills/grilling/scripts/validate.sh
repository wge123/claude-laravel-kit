#!/usr/bin/env bash
# Validate a saved grilling transcript/recap against template.md's turn shapes.
#
# Usage: scripts/validate.sh <path-to-transcript.md>
#
# Grilling's output lives in chat, not on disk — this validates a transcript
# or recap of a session that WAS saved to a file (e.g. pasted into a synthesis
# note, or captured for review). Expects turns separated by a markdown
# horizontal rule ("---" alone on a line), matching examples/sample.md's
# convention. If a transcript doesn't use that convention the block-level
# checks below won't fire meaningfully — global checks still run.
#
# Checks (deterministic, structural only — cannot verify judgment calls like
# "was this actually a decision, not a fact" or "was the recommendation any
# good"):
#   - No turn contains more than one "**Q:**" line (firehose anti-pattern)
#   - Every turn with a "**Q:**" also has "My recommendation:" (bare-question
#     anti-pattern)
#   - If a closing turn is present ("## Shared understanding reached"), it
#     has "Decisions locked in:" and does not also ask a new question
#   - No unresolved <angle-bracket> placeholder text left over from template.md
#
# Exit code: 0 if all checks pass, 1 if any check fails (failures are listed).
# Absence of a closing turn is a WARNING, not a failure — a mid-session
# transcript is a normal thing to save and check.

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-transcript.md>" >&2
  exit 2
fi

file="$1"
if [[ ! -f "$file" ]]; then
  echo "error: file not found: $file" >&2
  exit 2
fi

fail=0
note() { echo "FAIL: $1"; fail=1; }
warn() { echo "WARN: $1"; }

# Split into turns on a line that is exactly "---". Each turn goes to its own
# temp file so per-turn checks stay simple.
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
awk -v dir="$workdir" '
  BEGIN { n = 0; f = sprintf("%s/turn-%03d", dir, n) }
  /^---[[:space:]]*$/ { n++; f = sprintf("%s/turn-%03d", dir, n); next }
  { print > f }
' "$file"

turn_files=("$workdir"/turn-*)
if [[ ! -e "${turn_files[0]}" ]]; then
  turn_files=()
fi

closing_seen=0
for tf in "${turn_files[@]}"; do
  [[ -f "$tf" ]] || continue
  q_count=$(grep -cE '^\*\*Q:\*\*' "$tf" || true)
  has_closing=0
  grep -qF '## Shared understanding reached' "$tf" && has_closing=1

  if [[ "$q_count" -gt 1 ]]; then
    note "turn contains $q_count '**Q:**' lines (firehose — one question per turn): $tf"
  fi

  if [[ "$q_count" -ge 1 ]] && ! grep -qF 'My recommendation:' "$tf"; then
    note "turn has a '**Q:**' with no 'My recommendation:' (bare question): $tf"
  fi

  if [[ "$has_closing" -eq 1 ]]; then
    closing_seen=1
    if [[ "$q_count" -ge 1 ]]; then
      note "closing turn also contains a '**Q:**' — closing turn should recap, not ask: $tf"
    fi
    if ! grep -qF 'Decisions locked in:' "$tf"; then
      note "closing turn is missing 'Decisions locked in:'"
    fi
    if grep -qF 'Deferred / explicitly punted:' "$tf"; then
      # Heading present — must have at least one bullet under it, or it's a
      # forced-empty section (see template.md: omit the heading if unused).
      deferred_body="$(awk '/Deferred \/ explicitly punted:/{f=1;next} f{print}' "$tf")"
      if ! grep -qE '^\s*-\s+\S' <<<"$deferred_body"; then
        note "'Deferred / explicitly punted:' heading present but has no bullet under it — omit the heading instead of leaving it empty"
      fi
    fi
  fi
done

if [[ "$closing_seen" -eq 0 ]]; then
  warn "no closing turn ('## Shared understanding reached') found — fine for a mid-session transcript, but check this wasn't meant to be a finished one"
fi

# --- Unresolved template placeholders --------------------------------------
# template.md uses <angle-bracket> slots; a transcript that still has them
# means a turn was sent without filling the template.
if grep -qE '<[a-zA-Z][^>]*>' "$file"; then
  note "unresolved <placeholder> text found — a turn was sent without filling template.md's slots"
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $file passes structural checks (${#turn_files[@]} turn(s), closing turn: $([[ $closing_seen -eq 1 ]] && echo present || echo absent))"
fi
exit "$fail"
