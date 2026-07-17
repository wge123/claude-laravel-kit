#!/usr/bin/env bash
# validate.sh -- deterministic checks against a Dockerfile + docker-compose.yml
# produced by this skill. Not a linter substitute (hadolint/docker-compose
# config still worth running) -- this checks the specific patterns SKILL.md
# and template.md call for.
#
# Usage: scripts/validate.sh [Dockerfile] [compose-file]
#   Defaults: ./Dockerfile ./docker-compose.yml
#
# Exit 0 if all checks pass, 1 if any check fails.

set -u

DOCKERFILE="${1:-Dockerfile}"
COMPOSE_FILE="${2:-docker-compose.yml}"
FAILURES=0

pass() { printf "  PASS  %s\n" "$1"; }
fail() { printf "  FAIL  %s\n" "$1"; FAILURES=$((FAILURES + 1)); }
skip() { printf "  SKIP  %s\n" "$1"; }

echo "== Dockerfile: $DOCKERFILE =="
if [[ -f "$DOCKERFILE" ]]; then
  if grep -Eq '^FROM[[:space:]].*:latest([[:space:]]|$)' "$DOCKERFILE"; then
    fail "no :latest base image tags (pin exact versions)"
  else
    pass "no :latest base image tags"
  fi

  if grep -Eq '^USER[[:space:]]+(?!root)' "$DOCKERFILE" 2>/dev/null || \
     grep -Eq '^USER[[:space:]]+[^[:space:]]+' "$DOCKERFILE"; then
    if grep -Eq '^USER[[:space:]]+root([[:space:]]|$)' "$DOCKERFILE"; then
      fail "USER directive present but set to root -- use a non-root user"
    else
      pass "non-root USER directive present"
    fi
  else
    fail "no USER directive -- container will run as root"
  fi

  if grep -q '^HEALTHCHECK' "$DOCKERFILE"; then
    pass "HEALTHCHECK present"
  else
    fail "no HEALTHCHECK instruction"
  fi

  # crude secret-in-layer check: ENV/ARG assigning something that looks like
  # a live credential rather than a variable name or placeholder.
  if grep -Ei '^(ENV|ARG)[[:space:]]+[A-Z0-9_]*(KEY|SECRET|TOKEN|PASSWORD)[A-Z0-9_]*[[:space:]=]+.{6,}' "$DOCKERFILE" \
       | grep -Ev '=\$\{|=\$[A-Z]' >/dev/null; then
    fail "possible hardcoded secret in ENV/ARG -- inject at runtime instead"
  else
    pass "no obvious hardcoded secrets in ENV/ARG"
  fi

  dockerfile_dir="$(dirname "$DOCKERFILE")"
  if [[ -f "$dockerfile_dir/.dockerignore" ]]; then
    if grep -qx '\.git' "$dockerfile_dir/.dockerignore" && grep -qE '^\.env(\.\*)?$' "$dockerfile_dir/.dockerignore"; then
      pass ".dockerignore excludes .git and .env"
    else
      fail ".dockerignore exists but missing .git or .env exclusion"
    fi
  else
    fail "no .dockerignore next to $DOCKERFILE"
  fi
else
  skip "$DOCKERFILE not found"
fi

echo "== Compose file: $COMPOSE_FILE =="
if [[ -f "$COMPOSE_FILE" ]]; then
  if command -v docker >/dev/null 2>&1 && docker compose -f "$COMPOSE_FILE" config >/dev/null 2>&1; then
    pass "docker compose config: valid syntax"
  elif command -v docker >/dev/null 2>&1; then
    fail "docker compose config: invalid syntax"
  else
    skip "docker not available -- can't validate compose syntax"
  fi

  if grep -q 'privileged:[[:space:]]*true' "$COMPOSE_FILE"; then
    fail "privileged: true present -- avoid unless there's no alternative"
  else
    pass "no privileged: true"
  fi

  if grep -Eq ':latest["'"'"']?[[:space:]]*$' "$COMPOSE_FILE"; then
    fail "no :latest image tags in compose file"
  else
    pass "no :latest image tags in compose file"
  fi

  # db/cache-like services should not publish on 0.0.0.0 (bare "PORT:PORT" with
  # no host prefix binds all interfaces). Look at the lines *after* each
  # matching image: line, up to the next service's "ports:" block, for an
  # unbound host:container mapping.
  if grep -Ei -A6 'image:.*(postgres|mysql|mariadb|mongo|redis|rabbitmq|elasticsearch)' "$COMPOSE_FILE" \
       | grep -Eq '^\s*-\s*"?[0-9]+:[0-9]+"?\s*$'; then
    fail "a datastore service publishes a port without binding to 127.0.0.1 -- restrict to localhost"
  else
    pass "datastore services don't appear to publish on all interfaces"
  fi
else
  skip "$COMPOSE_FILE not found"
fi

echo
if [[ "$FAILURES" -eq 0 ]]; then
  echo "All checks passed."
  exit 0
else
  echo "$FAILURES check(s) failed."
  exit 1
fi
