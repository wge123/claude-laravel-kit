#!/usr/bin/env bash
# api-design: validate a filled-in API design doc (see ../template.md) against
# the structural and naming rules from SKILL.md.
#
# Usage:
#   scripts/validate.sh <path-to-design-doc.md>
#
# Checks (fail the run, exit 1):
#   - Required sections present (Endpoints, Resource Shape, Request, Response,
#     Auth & Authorization, Rate Limiting, Versioning Notes, Checklist)
#   - At least one endpoint row (| METHOD | /path | ...)
#   - URL paths under /api/v<N>/ are plural-looking, kebab-case, no verbs,
#     no snake_case
#   - Error Cases table has at least one populated status row
#
# Warnings (printed, don't fail the run):
#   - Success response block has no "data" key (only meaningful if the
#     project uses the wrapped envelope — see SKILL.md > Response Envelope
#     Variants; flat responses are a valid, deliberate choice)
#   - Unchecked items remain in the Checklist section
#
# Not checked (needs a human / an OpenAPI linter): whether the schema
# actually matches the handler code, whether status codes are semantically
# correct for the described behavior, singular-vs-plural resource naming.

set -uo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <path-to-design-doc.md>" >&2
  exit 2
fi

DOC="$1"

if [ ! -f "$DOC" ]; then
  echo "FAIL: file not found: $DOC" >&2
  exit 2
fi

errors=0
warnings=0

fail() {
  echo "FAIL: $1"
  errors=$((errors + 1))
}

warn() {
  echo "WARN: $1"
  warnings=$((warnings + 1))
}

pass() {
  echo "PASS: $1"
}

# --- Required sections ---------------------------------------------------

required_sections=(
  "## Endpoints"
  "## Resource Shape"
  "## Request"
  "## Response"
  "## Auth & Authorization"
  "## Rate Limiting"
  "## Versioning Notes"
  "## Checklist"
)

for section in "${required_sections[@]}"; do
  if grep -qF "$section" "$DOC"; then
    pass "section present: $section"
  else
    fail "missing section: $section"
  fi
done

# --- At least one endpoint row -------------------------------------------

if grep -qE '^\|\s*(GET|POST|PUT|PATCH|DELETE)\s*\|' "$DOC"; then
  pass "at least one endpoint row found"
else
  fail "no endpoint table row matching '| METHOD | /path | ... |'"
fi

# --- URL path conventions -------------------------------------------------
# Pull path-looking tokens (/api/v1/... or bare /resource/...) from the doc,
# strip query strings and path params, and check naming rules.

paths=()
while IFS= read -r line; do
  [ -n "$line" ] && paths+=("$line")
done < <(grep -oE '/api/v[0-9]+(/[A-Za-z0-9_:.-]+)*' "$DOC" | sort -u)

if [ "${#paths[@]}" -eq 0 ]; then
  warn "no /api/v<N>/... paths found to lint (skipping naming checks)"
else
  bad_naming=0
  for p in "${paths[@]}"; do
    # snake_case check: an underscore in any path segment
    if [[ "$p" == *_* ]]; then
      fail "path uses snake_case, expected kebab-case: $p"
      bad_naming=1
    fi
    # verb-in-path check: segment starting with a common CRUD verb, excluding
    # the version segment itself (v1, v2, ...) and path params (:id).
    IFS='/' read -ra segments <<< "$p"
    for seg in "${segments[@]}"; do
      [ -z "$seg" ] && continue
      [[ "$seg" =~ ^v[0-9]+$ ]] && continue
      [[ "$seg" == :* ]] && continue
      if [[ "$seg" =~ ^(get|list|fetch|create|update|remove)([A-Z_-]|$) ]]; then
        fail "path segment '$seg' looks like a verb (in $p) — resources are nouns"
        bad_naming=1
      fi
    done
  done
  [ "$bad_naming" -eq 0 ] && pass "URL paths are kebab-case with no verb segments (${#paths[@]} checked)"
fi

# --- Error Cases table has at least one populated row ---------------------

if grep -qE '^\|\s*[0-9]{3}\s*\|' "$DOC"; then
  pass "Error Cases table has at least one status-code row"
else
  fail "Error Cases table has no rows starting with a 3-digit status code"
fi

# --- Envelope consistency (warning only) -----------------------------------

if grep -qE '"data"\s*:' "$DOC"; then
  pass "response envelope uses a \"data\" key"
else
  warn "no \"data\" key found in any JSON block — fine for a deliberately flat envelope, otherwise check SKILL.md > Response Envelope Variants"
fi

# --- Checklist completion (warning only) ------------------------------------

unchecked=$(grep -cE '^\s*- \[ \]' "$DOC" || true)
if [ "$unchecked" -gt 0 ]; then
  warn "$unchecked unchecked item(s) remain in the Checklist section"
else
  pass "Checklist section fully checked off"
fi

# --- Summary ----------------------------------------------------------------

echo
echo "$errors error(s), $warnings warning(s)"

if [ "$errors" -gt 0 ]; then
  exit 1
fi
exit 0
