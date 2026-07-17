#!/usr/bin/env bash
# validate.sh — check a migration plan doc (template.md) for structural
# completeness, and optionally scan raw migration/SQL files for the
# anti-patterns listed in SKILL.md's Anti-Patterns table.
#
# Usage:
#   scripts/validate.sh <plan.md> [migration_file ...]
#
#   <plan.md>          required. A migration plan written from template.md
#                       (see examples/sample.md for a filled-out reference).
#   [migration_file..] optional. Any number of .sql/.ts/.py migration files
#                       referenced by the plan — gets a heuristic anti-pattern
#                       scan (missing DEFAULT, non-concurrent index, etc).
#
# Exit codes: 0 = plan structurally complete (warnings allowed), 1 = missing
# required section(s) or usage error.

set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <plan.md> [migration_file ...]" >&2
  exit 1
fi

plan="$1"
shift
migration_files=("$@")

if [[ ! -f "$plan" ]]; then
  echo "FAIL: plan file not found: $plan" >&2
  exit 1
fi

fail=0
warn=0

# --- Required sections (from template.md) ---------------------------------
required_sections=(
  "## Metadata"
  "## Change Summary"
  "## Classification"
  "## Safety Checklist"
  "## Migration Steps"
  "## Rollback Plan"
  "## Verification"
)

for section in "${required_sections[@]}"; do
  if ! grep -qF "$section" "$plan"; then
    echo "FAIL: missing required section: $section"
    fail=1
  fi
done

if ! grep -qE '^# Migration Plan:' "$plan"; then
  echo "FAIL: missing title line matching '# Migration Plan: <description>'"
  fail=1
fi

# --- Safety checklist must be fully checked off ----------------------------
# Any remaining "- [ ]" inside the Safety Checklist section means an
# unaddressed item. We scope the check to the section body to avoid false
# positives from other checklists (e.g. a copy-pasted template with unfilled
# Risks table).
safety_block=$(awk '/^## Safety Checklist/{flag=1; next} /^## /{flag=0} flag' "$plan")
unchecked=$(grep -c '^\s*- \[ \]' <<<"$safety_block" || true)
if [[ "$unchecked" -gt 0 ]]; then
  echo "WARN: Safety Checklist has $unchecked unchecked item(s) — confirm they're intentionally skipped, not forgotten"
  warn=1
fi

# --- Reversibility: DOWN or explicit irreversible marker per step ----------
if grep -qE '^\s*-\s*\*\*Reversible\?\*\*:\s*No' "$plan"; then
  if ! grep -qiE 'irreversible' "$plan"; then
    echo "WARN: plan marked non-reversible but no 'Irreversible: <reason>' note found in Migration Steps"
    warn=1
  fi
fi

# --- Optional: anti-pattern scan on referenced migration files -------------
for f in "${migration_files[@]:-}"; do
  [[ -z "$f" ]] && continue
  if [[ ! -f "$f" ]]; then
    echo "WARN: migration file not found, skipping scan: $f"
    warn=1
    continue
  fi

  # NOT NULL added without a DEFAULT on the same statement (rough heuristic:
  # same line, case-insensitive) — full rewrite risk on existing tables.
  if grep -inE 'add column.*not null' "$f" | grep -viE 'default' >/dev/null 2>&1; then
    echo "WARN: $f — possible ADD COLUMN ... NOT NULL without DEFAULT (locks + rewrites table)"
    warn=1
  fi

  # CREATE INDEX without CONCURRENTLY
  if grep -inE 'create( unique)? index' "$f" | grep -viE 'concurrently' >/dev/null 2>&1; then
    echo "WARN: $f — CREATE INDEX without CONCURRENTLY (blocks writes during build)"
    warn=1
  fi

  # ADD CONSTRAINT ... FOREIGN KEY without NOT VALID
  if grep -inE 'add constraint.*foreign key' "$f" | grep -viE 'not valid' >/dev/null 2>&1; then
    echo "WARN: $f — ADD CONSTRAINT ... FOREIGN KEY without NOT VALID (validates all rows under lock)"
    warn=1
  fi
done

if [[ "$fail" -eq 0 ]]; then
  echo "OK: plan is structurally complete$([[ $warn -eq 1 ]] && echo ' (with warnings above)')"
fi

exit "$fail"
