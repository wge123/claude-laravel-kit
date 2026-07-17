#!/usr/bin/env bash
# Validate a walkthrough runsheet against the structure in template.md.
# Read-only — never edits.
#
# Usage: scripts/validate.sh <path-to-runsheet.md>
#   e.g. scripts/validate.sh plans/add-rate-limiting.runsheet.md
#
# Exits 0 with "OK" if all checks pass. Exits 1 and lists every failure
# otherwise (does not stop at the first one, so a single run shows the
# whole punch list).

set -u

fail=0
warn() { echo "FAIL: $1"; fail=1; }

file="${1:-}"
if [[ -z "$file" ]]; then
  echo "Usage: $0 <path-to-runsheet.md>" >&2
  exit 2
fi
if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

# --- filename convention --------------------------------------------------
base="$(basename "$file")"
if [[ ! "$base" =~ \.runsheet\.md$ ]]; then
  warn "filename '$base' should end in .runsheet.md"
fi

# --- required top-level sections ------------------------------------------
require_section() {
  local heading="$1"
  grep -qE "^#{1,2} ${heading}" "$file" || warn "missing section: '${heading}'"
}

require_section "Runsheet:"
require_section "Units"
require_section "Walkthrough log"

# --- header metadata fields -------------------------------------------------
for field in "Source plan\(s\)" "Date" "Git rev"; do
  grep -qE "^\- \*\*${field}\*\*:" "$file" || warn "missing header field: **${field}**"
done

# --- at least one unit, each with every required field ---------------------
unit_headings=$(grep -cE "^### S[0-9]+ — " "$file")
if [[ "$unit_headings" -eq 0 ]]; then
  warn "no unit headings found — expected '### S01 — <goal>' style entries"
else
  # Check each required per-unit field appears at least as many times as
  # there are units (a rough per-unit completeness check, not per-block).
  for field in "files" "pre" "do" "accept" "depends" "agent-ready"; do
    count=$(grep -cE "^\- \*\*${field}\*\*:" "$file")
    if [[ "$count" -lt "$unit_headings" ]]; then
      warn "field '**${field}**:' appears ${count} times but there are ${unit_headings} units — every unit needs one"
    fi
  done
  # parallel-group and size share a line with depends in the template.
  pg_count=$(grep -cE "\*\*parallel-group\*\*:" "$file")
  size_count=$(grep -cE "\*\*size\*\*:" "$file")
  [[ "$pg_count" -lt "$unit_headings" ]] && warn "field '**parallel-group**:' missing on some unit(s)"
  [[ "$size_count" -lt "$unit_headings" ]] && warn "field '**size**:' missing on some unit(s)"
fi

# --- agent-ready: no must carry a reason ------------------------------------
if grep -qE "^\- \*\*agent-ready\*\*: no( |$)" "$file"; then
  grep -qE "^\- \*\*agent-ready\*\*: no( )?—" "$file" || \
    warn "an 'agent-ready: no' line is missing its '— <reason>' suffix"
fi

# --- BLOCKED units must have a matching Decisions-needed row ---------------
if grep -qE "BLOCKED\(D[0-9]+\)" "$file"; then
  if ! grep -qE "^\| *D[0-9]+ *\|" "$file"; then
    warn "a unit references BLOCKED(D<n>) but no Decisions needed table row was found"
  fi
fi

# --- vague step red flags (reference.md 'Vague step red flags') ------------
if grep -niE "^\- \*\*do\*\*:.*(update as needed|handle edge cases|as appropriate|wire it up|clean up|make sure .* works)" "$file" > /dev/null; then
  warn "vague 'do' field found — see reference.md 'Vague step red flags'"
fi

# --- walkthrough log has at least one row if the section is non-empty ------
log_line=$(grep -n "^## Walkthrough log" "$file" | head -1 | cut -d: -f1)
if [[ -n "$log_line" ]]; then
  log_rows=$(tail -n "+$((log_line + 1))" "$file" | grep -cE "^\| \`.*\` \|")
  if [[ "$log_rows" -eq 0 ]]; then
    warn "Walkthrough log section has no ledger rows — if the plan needed zero corrections, say so in one line instead of an empty table"
  fi
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $file passes structural validation"
  exit 0
else
  exit 1
fi
