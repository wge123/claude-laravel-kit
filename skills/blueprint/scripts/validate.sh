#!/usr/bin/env bash
# Validate a blueprint plan file against the required structure in
# template.md / templates/plan-skeleton.md. Read-only — never edits.
#
# Usage: scripts/validate.sh <path-to-plan.md>
#   e.g. scripts/validate.sh plans/rate-limit-export-endpoint.md
#
# Exits 0 with "OK" if all checks pass. Exits 1 and lists every failure
# otherwise (does not stop at the first one, so a single run shows the
# whole punch list).

set -u

fail=0
warn() { echo "FAIL: $1"; fail=1; }

file="${1:-}"
if [[ -z "$file" ]]; then
  echo "Usage: $0 <path-to-plan.md>" >&2
  exit 2
fi
if [[ ! -f "$file" ]]; then
  echo "FAIL: file not found: $file"
  exit 1
fi

# --- filename convention -----------------------------------------------
base="$(basename "$file")"
if [[ ! "$base" =~ ^[a-z0-9]+(-[a-z0-9]+)*\.md$ ]]; then
  warn "filename '$base' is not kebab-case .md (expected e.g. migrate-database-to-postgresql.md)"
fi

# --- document-level required sections -----------------------------------
require_section() {
  local heading="$1"
  grep -qE "^#{1,2} ${heading}" "$file" || warn "missing section: '${heading}'"
}

require_section "Plan:"
require_section "Objective"
require_section "Dependency graph"
require_section "Parallel groups"
require_section "Steps"
require_section "Review record"
require_section "Change log"

# --- header metadata fields ----------------------------------------------
for field in "Slug" "Created" "Status" "Mode"; do
  grep -qE "^\*\*${field}\*\*:" "$file" || warn "missing header field: **${field}**:"
done

# --- at least one step block, and every step block has required fields --
step_count=$(grep -cE "^## Step [0-9]+ " "$file")
if [[ "$step_count" -eq 0 ]]; then
  warn "no '## Step N — <title>' blocks found"
else
  echo "INFO: found $step_count step block(s)"
fi

for field in "ID" "Depends on" "Blocks" "Parallel group" "Model tier" "Branch/PR"; do
  n=$(grep -cE "^\*\*${field}\*\*:" "$file")
  if [[ "$n" -lt "$step_count" ]]; then
    warn "field '**${field}**:' appears $n time(s), expected $step_count (one per step)"
  fi
done

for sub in "Context brief" "Tasks" "Verification" "Exit criteria" "Rollback"; do
  n=$(grep -cE "^### ${sub}" "$file")
  if [[ "$n" -lt "$step_count" ]]; then
    warn "subsection '### ${sub}' appears $n time(s), expected $step_count (one per step)"
  fi
done

# --- exit criteria and tasks use checkboxes, not prose -------------------
if [[ "$step_count" -gt 0 ]] && ! grep -qE "^\s*- \[ \]" "$file"; then
  warn "no '- [ ]' checkbox items found — Tasks/Exit criteria should be checkboxes"
fi

# --- dependency graph is a fenced mermaid block ---------------------------
if grep -q "^## Dependency graph" "$file"; then
  grep -qE '```mermaid' "$file" || warn "Dependency graph section has no \`\`\`mermaid block"
fi

# --- vague exit criteria red flags ----------------------------------------
if grep -niE "^\s*- \[ \].*(looks good|works correctly|is done|works fine)\s*$" "$file" > /dev/null; then
  warn "vague exit criterion found (e.g. 'looks good') — see reference.md anti-pattern catalog"
fi

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $file passes structural validation"
  exit 0
else
  exit 1
fi
