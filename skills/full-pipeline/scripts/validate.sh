#!/usr/bin/env bash
# validate.sh — structural check for a saved full-pipeline run report.
#
# full-pipeline's output is normally chat-only; this validates a copy saved
# to a file (e.g. `/full-pipeline ... | tee run.log`, or the report pasted
# into a .md file), against the structure in template.md.
#
# Usage: scripts/validate.sh <path-to-run-report>
# Exit codes: 0 = structurally valid, 1 = usage error, 2+ = validation failure

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <path-to-run-report>" >&2
  exit 1
fi

report="$1"
fail=0

if [[ ! -f "$report" ]]; then
  echo "FAIL: file not found: $report" >&2
  exit 1
fi

note_fail() {
  echo "FAIL: $1" >&2
  fail=1
}

# 1. TDD assessment block with a valid verdict must be present.
if ! grep -q '── TDD assessment ─' "$report"; then
  note_fail "missing '── TDD assessment ─' block"
else
  verdict_line=$(grep -m1 'verdict:' "$report" || true)
  if ! echo "$verdict_line" | grep -qE 'verdict:\s*(yes|partial|no)\s*$'; then
    note_fail "TDD verdict line missing or not one of yes|partial|no: '$verdict_line'"
  fi
fi

# 2. At least one step header, each matching "── Step N/T: Name ──".
# (Avoid mapfile/readarray — not present in macOS's stock bash 3.2.)
step_header_count=0
first_total=""
prev_n=0
while IFS= read -r h; do
  [[ -z "$h" ]] && continue
  step_header_count=$((step_header_count + 1))
  n=$(echo "$h" | grep -oE 'Step [0-9]+' | grep -oE '[0-9]+')
  t=$(echo "$h" | grep -oE '/[0-9]+' | head -1 | tr -d '/')
  if [[ -z "$first_total" ]]; then
    first_total="$t"
  elif [[ "$t" != "$first_total" ]]; then
    note_fail "inconsistent step total T across headers ($first_total vs $t in: $h)"
  fi
  if (( n <= prev_n )); then
    note_fail "step numbers are not strictly increasing (saw $n after $prev_n)"
  fi
  prev_n=$n
done < <(grep -oE '── Step [0-9]+/[0-9]+: [^─]+──' "$report" || true)

if [[ $step_header_count -eq 0 ]]; then
  note_fail "no '── Step N/T: <name> ──' headers found"
fi

# 3. Exactly one terminal block: success XOR failure, not both, not neither.
has_success=0
has_failure=0
grep -q '^Pipeline complete\.' "$report" && has_success=1
grep -q '^PIPELINE FAILED at Step' "$report" && has_failure=1

if [[ $has_success -eq 1 && $has_failure -eq 1 ]]; then
  note_fail "report contains both a success block and a failure block"
elif [[ $has_success -eq 0 && $has_failure -eq 0 ]]; then
  note_fail "report has neither a 'Pipeline complete.' success block nor a 'PIPELINE FAILED at Step' failure block"
fi

# 4. Failure block must carry all four required lines.
if [[ $has_failure -eq 1 ]]; then
  for field in "Reason:" "Completed:" "Fix:"; do
    grep -q "  $field" "$report" || note_fail "failure block missing '$field' line"
  done
fi

# 5. Success block must carry the summary lines.
if [[ $has_success -eq 1 ]]; then
  for field in "Plan:" "Post-flight:"; do
    grep -q "  $field" "$report" || note_fail "success block missing '$field' line"
  done
fi

if [[ $fail -eq 0 ]]; then
  echo "OK: $report is structurally valid"
  exit 0
else
  exit 2
fi
