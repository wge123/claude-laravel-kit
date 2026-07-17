#!/usr/bin/env bash
# Validate a blueprint file AFTER /blueprint-review has run against it —
# checks the file carries the required one-line footnote and does not
# carry the leftover per-finding report content that belongs in chat only
# (see SKILL.md step_6 rule 5, reference.md "Re-review of an already-
# reviewed blueprint"). Read-only — never edits.
#
# Usage: scripts/validate.sh <path-to-blueprint.md>
#   e.g. scripts/validate.sh plans/redis-session-store.md
#
# Exits 0 with "OK" if all checks pass. Exits 1 and lists every failure
# otherwise (does not stop at the first one, so a single run shows the
# whole punch list).

set -u

fail=0
warn() { echo "FAIL: $1"; fail=1; }
info() { echo "INFO: $1"; }

file="${1:-}"
if [[ -z "$file" ]]; then
  echo "Usage: $0 <path-to-blueprint.md>" >&2
  exit 2
fi
if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

footnote_re='_Reviewed by /blueprint-review on .+\(.+\) — [0-9]+ CRITICAL, [0-9]+ HIGH, [0-9]+ MEDIUM applied\. See chat report for details\._'

# --- footnote presence and count -----------------------------------------
footnote_count=$(grep -cE "$footnote_re" "$file")
if [[ "$footnote_count" -eq 0 ]]; then
  warn "no '_Reviewed by /blueprint-review...' footnote found — has this file actually been reviewed?"
elif [[ "$footnote_count" -gt 1 ]]; then
  warn "footnote appears $footnote_count times — a re-review should REPLACE the prior footnote, not append a second one"
else
  info "footnote found (1 occurrence)"
fi

# --- footnote should be near the end of the file, not buried mid-document -
if [[ "$footnote_count" -eq 1 ]]; then
  total_lines=$(wc -l < "$file")
  footnote_line=$(grep -nE "$footnote_re" "$file" | head -1 | cut -d: -f1)
  # allow the footnote to be within the last 10 lines (accounts for the
  # preceding "---" separator and trailing blank lines)
  if (( total_lines - footnote_line > 10 )); then
    warn "footnote is on line $footnote_line of $total_lines — expected it near the end of the file (last ~10 lines)"
  fi
fi

# --- no leftover full-report content in the blueprint body ----------------
# These headings belong ONLY in the chat report (template.md Variant 1),
# never written into the blueprint file itself.
leftover_headings=(
  "^#+\s*Blueprint Review:"
  "^#+\s*CRITICAL Findings"
  "^#+\s*HIGH Findings"
  "^#+\s*Cross-Expert Conflicts"
  "^#+\s*Experts Dispatched"
)
for pat in "${leftover_headings[@]}"; do
  if grep -qE "$pat" "$file"; then
    warn "found leftover report heading matching '$pat' in the blueprint body — full reports belong in chat, the file gets only the one-line footnote"
  fi
done

# --- no leftover Summary table (Severity | Count | Experts) ---------------
if grep -qE '^\|\s*Severity\s*\|\s*Count\s*\|' "$file"; then
  warn "found a 'Severity | Count | ...' table in the blueprint body — this belongs in the chat report only"
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $file passes post-review validation"
  exit 0
else
  exit 1
fi
