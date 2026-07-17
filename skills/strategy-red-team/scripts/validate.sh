#!/usr/bin/env bash
# validate.sh — structural check for a strategy-red-team report.
#
# Usage: scripts/validate.sh <path-to-report.md>
#
# Checks the deterministic parts of SKILL.md's "Structure the output"
# contract and Bans section. It cannot judge whether an attack is a real
# steelman or whether a failure mode is genuinely specific to the plan —
# that's a judgment call for the reviewer, not this script. What it can
# catch: missing sections, a kill-list outside the 3–5 range, incomplete
# per-claim fields, and the banned generic-risk line items.

set -euo pipefail

fail() { echo "FAIL: $1"; STATUS=1; }
warn() { echo "WARN: $1"; }

STATUS=0

if [ $# -ne 1 ]; then
  echo "usage: $0 <path-to-report.md>" >&2
  exit 2
fi

FILE="$1"

if [ ! -f "$FILE" ]; then
  echo "FAIL: no such file: $FILE" >&2
  exit 2
fi

# --- required top-level structure -----------------------------------------

grep -qE '^## Red-Team:' "$FILE" || fail "missing '## Red-Team: <plan>' title line"
grep -qE '^### Top Kill-Assumptions' "$FILE" || fail "missing '### Top Kill-Assumptions' section"
grep -qE "^### What's Well-Reasoned" "$FILE" || fail "missing \"### What's Well-Reasoned\" section"
grep -qE '^### What I Couldn.t Assess' "$FILE" || fail "missing '### What I Couldn't Assess' section"

# --- kill-assumption count (3–5, per SKILL.md Step 4 / Bans) -------------

CLAIM_COUNT=$(grep -cE '^\- \*\*Claim:\*\*' "$FILE" || true)

if [ "$CLAIM_COUNT" -eq 0 ]; then
  fail "no '- **Claim:**' entries found under Top Kill-Assumptions"
elif [ "$CLAIM_COUNT" -gt 5 ]; then
  fail "found $CLAIM_COUNT kill-assumptions; SKILL.md caps this at 5 max"
elif [ "$CLAIM_COUNT" -lt 3 ]; then
  warn "found $CLAIM_COUNT kill-assumptions (below the usual 3–5); only" \
       "acceptable when the plan itself is short or unusually sound" \
       "(see reference.md 'Edge cases')"
fi

# --- every kill-assumption has all four required fields -------------------

for field in 'Fails if:' 'Evidence to get this week:' 'Kill criterion:' 'Cheapest test:'; do
  COUNT=$(grep -cF -- "**${field}**" "$FILE" || true)
  if [ "$COUNT" -lt "$CLAIM_COUNT" ]; then
    fail "found $COUNT '**${field}**' fields but $CLAIM_COUNT claims — every claim needs all four fields"
  fi
done

# --- unordered/unranked output ban: no numbered or bulleted "risks" list
#     substituting for the ranked Claim/Fails-if structure -----------------

if grep -qiE '^\s*[-*]\s*(risk|concern)\s*:' "$FILE"; then
  fail "found a bare 'Risk:' / 'Concern:' line item — output must use the" \
       " Claim/Fails-if/Evidence/Kill-criterion/Cheapest-test structure," \
       " not a generic risk list"
fi

# --- banned generic risk-category line items (SKILL.md "Bans") -----------

BANNED_TERMS=(
  'execution risk'
  'scope creep'
  'technical debt'
  'adoption risk'
  'timeline risk'
)

for term in "${BANNED_TERMS[@]}"; do
  if grep -iqF -- "$term" "$FILE"; then
    fail "found banned generic risk term '$term' — name the specific" \
         " mechanism instead (see reference.md 'Failure-mode phrasing')"
  fi
done

# --- close-out action present ---------------------------------------------

grep -qiE 'next action|cheapest test' "$FILE" || \
  warn "no explicit next-action line found at the end — SKILL.md" \
       " 'Afterwards' requires ending on the top cheapest test"

if [ "$STATUS" -eq 0 ]; then
  echo "OK: $FILE passes structural checks ($CLAIM_COUNT kill-assumptions)"
fi

exit "$STATUS"
