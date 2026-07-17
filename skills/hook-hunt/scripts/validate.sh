#!/usr/bin/env bash
# Validate a HOOKS-PROPOSAL.md against the structure in template.md.
# Read-only — never edits. Lists every failure (doesn't stop at the first).
#
# Usage: scripts/validate.sh <path-to-HOOKS-PROPOSAL.md>
set -u

file="${1:-}"
if [[ -z "$file" ]]; then echo "Usage: $0 <path-to-HOOKS-PROPOSAL.md>" >&2; exit 2; fi
if [[ ! -f "$file" ]]; then echo "FAIL: file not found: $file"; exit 1; fi

fail=0
need() { grep -qiE "$1" "$file" || { echo "FAIL: missing section — $2"; fail=1; }; }

need '^#[[:space:]].*Safety Hooks Proposal'         "title 'Safety Hooks Proposal — <repo>'"
need '^##[[:space:]]+Stack'                          "'## Stack' section"
need '^##[[:space:]]+Hazards found'                  "'## Hazards found' section"
need '^##[[:space:]]+Recommendations'               "'## Recommendations' section"
need 'MUST-HAVE'                                     "at least one [MUST-HAVE] recommendation"
need '^##[[:space:]]+Deliberately NOT proposed'      "'## Deliberately NOT proposed' (trust/coverage section)"
need '[Rr]esidual risk'                              "residual-risk note (what hooks don't cover)"

# Advisory-only guard: a proposal must not claim it installed anything.
if grep -qiE '(installed|wired|enabled) (the|these) hook' "$file"; then
  echo "FAIL: proposal claims hooks were installed — it must stay advisory"; fail=1
fi

# Every recommendation should carry evidence (a file ref or command).
if ! grep -qiE 'Neutralizes:' "$file"; then
  echo "FAIL: no 'Neutralizes:' evidence lines under recommendations"; fail=1
fi

if [[ $fail -eq 0 ]]; then echo "OK: $file is structurally valid"; exit 0; else exit 1; fi
