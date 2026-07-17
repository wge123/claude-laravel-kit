#!/usr/bin/env bash
# Validate a weigh output artifact against the structural rules in SKILL.md.
#
# Usage: scripts/validate.sh <path-to-weigh-output.md>
#
# Checks (deterministic, structural only — cannot verify judgment calls like
# "is this steelman actually fair" or "is this criterion truly operational"):
#   - Mode line present and recognized (quick weigh / deep weigh)
#   - Required sections for that mode are present
#   - At least 3 positions present
#   - A scoring table exists with justified (non-bare) cells
#   - Call, switch-condition, and bias audit are present
#   - None of the R9-banned phrases appear anywhere in the file
#
# Exit code: 0 if all checks pass, 1 if any check fails (failures are listed).

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-weigh-output.md>" >&2
  exit 2
fi

file="$1"
if [[ ! -f "$file" ]]; then
  echo "error: file not found: $file" >&2
  exit 2
fi

fail=0
note() { echo "FAIL: $1"; fail=1; }

content="$(cat "$file")"

# --- Mode detection --------------------------------------------------------
if grep -qiE '\*\*Mode:\*\*\s*quick weigh' <<<"$content"; then
  mode="quick"
elif grep -qiE '\*\*Mode:\*\*\s*deep weigh' <<<"$content"; then
  mode="deep"
else
  note "no recognized '**Mode:** quick weigh' or '**Mode:** deep weigh' line found"
  mode=""
fi

# --- Position count (rough heuristic: bold "A:"/"B:"/"C:" markers or ### Position headers)
pos_count=0
if [[ "$mode" == "quick" ]]; then
  pos_count=$(grep -cE '^\s*-\s*\*\*[A-Z]:\*\*' <<<"$content" || true)
elif [[ "$mode" == "deep" ]]; then
  pos_count=$(grep -cE '^###\s*Position\s+[A-Z]' <<<"$content" || true)
fi
if [[ -n "$mode" && "$pos_count" -lt 3 ]]; then
  note "found only $pos_count position(s); R1 requires >=3 (or an explicit stated exception, see failure_modes)"
fi

# --- Required sections per mode --------------------------------------------
require() {
  local pattern="$1" label="$2"
  grep -qiE "$pattern" <<<"$content" || note "missing required section: $label"
}

if [[ "$mode" == "quick" ]]; then
  require '\*\*Question \(reframed\):\*\*' "Question (reframed)"
  require '\*\*Positions:\*\*'               "Positions"
  require '\*\*Criteria:\*\*'                "Criteria"
  require '\*\*Scoring:\*\*'                 "Scoring"
  require '\*\*Call:\*\*'                    "Call"
  require '\*\*Switch-condition:\*\*'        "Switch-condition"
  require '\*\*Dissent preserved:\*\*'       "Dissent preserved"
  require '\*\*Bias audit:\*\*'              "Bias audit"
elif [[ "$mode" == "deep" ]]; then
  require '^## Frame'                        "## Frame"
  require '^## Positions'                    "## Positions"
  require '^## Criteria'                     "## Criteria"
  require 'Steelman'                         "Steelman + Strongest Objection"
  require 'Strongest objection'              "Strongest objection"
  require '^## Scoring'                      "## Scoring"
  require '^## Call'                         "## Call"
  require '\*\*Tentative:\*\*|wins if'       "Tentative call or values-laden switch-conditions (R12)"
  require '^## Bias audit'                   "## Bias audit"
fi

# --- Scoring table: reject bare-number cells (R15) --------------------------
# A justified cell looks like "3: reason" or "3 — reason"; a bare cell is
# just a lone digit between pipes.
if [[ -n "$mode" ]] && grep -qE '\|\s*[1-5]\s*\|' <<<"$content"; then
  note "scoring table has a bare-number cell with no justification (R15) — expected 'n: reason' or 'n — reason'"
fi

# --- R9 banned phrases -------------------------------------------------------
banned=(
  "you're right" "great question" "good point" "as you suggested" "I agree"
  "interesting question" "let me know if" "hope this helps"
  "happy to dig deeper" "feel free to push back" "that's a fair point"
  "to be fair" "in fairness to" "some might argue" "a possible concern"
  "one could say" "critics might contend" "it's sometimes claimed"
)
for phrase in "${banned[@]}"; do
  if grep -qiF "$phrase" <<<"$content"; then
    note "banned phrase (R9) present: \"$phrase\""
  fi
done

if [[ "$fail" -eq 0 ]]; then
  echo "OK: $file passes structural checks (mode: ${mode:-unknown})"
fi
exit "$fail"
