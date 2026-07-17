#!/usr/bin/env bash
# Validate a playwright-cli task report against template.md's structure.
#
# Usage: scripts/validate.sh path/to/report.md
#
# Checks (hard failures -> exit 1):
#   - Required sections present: Goal, Session, Steps, Result, Cleanup
#   - Steps section contains at least one playwright-cli command
#   - Cleanup section mentions closing the session, or explicitly says it
#     was left open on purpose
#
# Checks (warnings -> printed, do not fail the run):
#   - Artifacts table rows using the default auto-generated timestamped
#     filename instead of an explicit --filename= path

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <report.md>" >&2
  exit 2
fi

report="$1"

if [[ ! -f "$report" ]]; then
  echo "FAIL: file not found: $report" >&2
  exit 1
fi

fail=0

# Extract the body of a "## Section" heading up to the next "## " heading (or EOF).
section_body() {
  local heading="$1"
  awk -v h="## $heading" '
    $0 == h { found=1; next }
    found && /^## / { exit }
    found { print }
  ' "$report"
}

required_sections=(Goal Session Steps Result Cleanup)
for s in "${required_sections[@]}"; do
  if ! grep -qE "^## ${s}[[:space:]]*$" "$report"; then
    echo "FAIL: missing required section: ## ${s}" >&2
    fail=1
  fi
done

if [[ $fail -eq 0 ]]; then
  steps_body="$(section_body "Steps")"
  if ! grep -q 'playwright-cli' <<<"$steps_body"; then
    echo "FAIL: Steps section has no playwright-cli command" >&2
    fail=1
  fi

  cleanup_body="$(section_body "Cleanup")"
  if ! grep -qiE 'close|left open|kept open|still running' <<<"$cleanup_body"; then
    echo "FAIL: Cleanup section doesn't confirm the session was closed or explain why it's still open" >&2
    fail=1
  fi

  # Warning-only: flag deliverable artifacts using default timestamped names.
  artifacts_body="$(section_body "Artifacts")"
  if grep -qE '\.(png|jpe?g|pdf|webm|trace|ya?ml|json)' <<<"$artifacts_body"; then
    while IFS= read -r line; do
      if grep -qE '[a-zA-Z-]+-[0-9]{4}-[0-9]{2}-[0-9]{2}T' <<<"$line"; then
        echo "WARN: artifact path looks auto-generated (timestamped) — use --filename= for deliverables: $line" >&2
      fi
    done <<<"$artifacts_body"
  fi
fi

if [[ $fail -ne 0 ]]; then
  exit 1
fi

echo "OK: $report passes validation"
