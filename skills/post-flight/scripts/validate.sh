#!/usr/bin/env bash
# Validate a post-flight report against the required structure in
# template.md. Read-only — never edits.
#
# Post-flight's output is conversational by default (see reference.md
# "Saving the report"), so this script has no fixed input path. Run it
# against a saved copy — e.g. write the drafted response to a scratch file
# before presenting it, as a self-check — or against an archived report.
#
# Usage: scripts/validate.sh <path-to-report.md>
#   e.g. scripts/validate.sh /tmp/post-flight-report.md
#
# Exits 0 with "OK" if all checks pass. Exits 1 and lists every failure
# otherwise (does not stop at the first one, so a single run shows the
# whole punch list).

set -u

fail=0
warn() { echo "FAIL: $1"; fail=1; }

file="${1:-}"
if [[ -z "$file" ]]; then
  echo "Usage: $0 <path-to-report.md>" >&2
  exit 2
fi
if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

# --- title line -----------------------------------------------------------
grep -qE "^## Post-Flight:" "$file" || warn "missing title line: '## Post-Flight: <what was verified>'"

# --- required numbered sections, in order ---------------------------------
require_section() {
  local n="$1" heading="$2"
  grep -qE "^### ${n}\. ${heading}" "$file" || warn "missing section: '### ${n}. ${heading}'"
}

require_section 1 "Automated Check Results"
require_section 2 "Change Summary"
require_section 3 "Reviewer Findings"
require_section 4 "Manual Test Plan"
# Section 5 (Risk Flags) is optional — template.md says omit it if genuinely
# none, so its absence is not itself a failure.

# --- section 1: must be a table with a Status column -----------------------
if grep -qE "^### 1\. Automated Check Results" "$file"; then
  awk '/^### 1\./{f=1;next}/^### /{f=0}f' "$file" | grep -qE '^\|.*Status.*\|' \
    || warn "section 1 has no '| Check | Status | Details |'-style table header"
fi

# --- section 3: findings use file:line + severity grouping -----------------
if grep -qE "^### 3\. Reviewer Findings" "$file"; then
  body="$(awk '/^### 3\./{f=1;next}/^### /{f=0}f' "$file")"
  if ! grep -qiE "no (matching )?reviewer agent" <<<"$body"; then
    grep -qE '\*\*(CRITICAL|HIGH|MEDIUM)\*\*' <<<"$body" \
      || warn "section 3 has neither a severity tier (**CRITICAL**/**HIGH**/**MEDIUM**) nor a 'no matching reviewer agent' note"
  fi
fi

# --- section 4: must contain Prerequisites checkboxes and a Feature block --
if grep -qE "^### 4\. Manual Test Plan" "$file"; then
  body="$(awk '/^### 4\./{f=1;next}/^### /{f=0}f' "$file")"
  grep -qE '^\s*- \[ \]' <<<"$body" || warn "section 4 has no '- [ ]' checkbox items (expected under Prerequisites)"
  grep -qE '^#### Feature:' <<<"$body" || warn "section 4 has no '#### Feature: <name>' block"
fi

# --- vague status/outcome red flags ----------------------------------------
if grep -niE '(works correctly|looks good|is fine|works fine)\s*$' "$file" > /dev/null; then
  warn "vague outcome found (e.g. 'works correctly') — expected outcomes must be specific, see template.md"
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $file passes structural validation"
  exit 0
else
  exit 1
fi
