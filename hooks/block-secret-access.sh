#!/bin/sh
# block-secret-access.sh — PreToolUse guard (Read|Edit|Write|Bash).
#
# Keeps Claude from pulling secrets into context during grind sessions:
#   - Read/Edit/Write of a secret file (.env, private keys, auth.json, ...)
#   - Bash commands that print a secret file's CONTENTS (cat/grep/head/... .env)
#   - Bash env-dumps (printenv, bare `env`) that would spill loaded secrets
#
# Deliberately DOES allow, because they don't surface secret contents to Claude:
#   - Reading template files: .env.example / .env.dist / .env.sample / .env.template
#   - Copying/moving them: `cp .env.example .env`, `mv`, `ln`, `rm`, `touch`, `ls`
#
# Contract: exit 0 = allow, exit 2 = block (stderr is shown to Claude).
# Tune the two pattern blocks below for your repo.
set -u

. "$(dirname "$0")/lib/json.sh"

JSON=$(cat)
TOOL=$(hook_field "$JSON" tool_name)

# ── Secret file patterns ────────────────────────────────────────────────────
# A string matching SECRET_FILES is blocked UNLESS it also matches SECRET_ALLOW
# (the template files, which are meant to be read). Boundaries are written to
# work in BOTH a bare file path (/app/.env) and inside a shell command
# (cat .env) — a secret filename is bounded by start/end or any non-filename
# character, so `.env` after a space matches but `.environment` does not.
B='($|[^[:alnum:]])'   # right boundary
SECRET_FILES="\.env${B}|\.(pem|key|p12|pfx|jks|keystore)${B}|id_(rsa|dsa|ecdsa|ed25519)${B}|auth\.json${B}|\.netrc${B}|\.pgpass${B}|credentials(\.json)?${B}"
SECRET_ALLOW='\.env\.(example|dist|sample|template)($|[^[:alnum:]])'

is_secret_path() {
  printf '%s' "$1" | grep -qiE "$SECRET_FILES" || return 1
  printf '%s' "$1" | grep -qiE "$SECRET_ALLOW" && return 1
  return 0
}

block() {
  printf 'BLOCKED by block-secret-access hook: %s\n' "$1" >&2
  printf 'Secrets must not be read into the session. If this is a false positive, edit hooks/block-secret-access.sh or ask the user to run the command themselves.\n' >&2
  exit 2
}

case "$TOOL" in
  Read|Edit|Write|NotebookEdit)
    FP=$(hook_field "$JSON" tool_input.file_path)
    [ -n "$FP" ] && is_secret_path "$FP" && block "$TOOL of secret file '$FP'"
    ;;
  Bash)
    CMD=$(hook_field "$JSON" tool_input.command)
    [ -z "$CMD" ] && exit 0

    # Env-dump commands that would spill loaded secrets.
    if printf '%s' "$CMD" | grep -qE '(^|[;&|[:space:]])printenv([[:space:]]|$)' \
       || printf '%s' "$CMD" | grep -qE '(^|[;&|])[[:space:]]*env[[:space:]]*($|[|>])'; then
      block "environment dump ('$CMD') — would expose loaded secrets"
    fi

    # Content-reading verbs applied to a secret file. cp/mv/ln/rm/touch/ls are
    # NOT read verbs, so `cp .env.example .env` sails through.
    READ_VERBS='cat|bat|less|more|head|tail|nl|tac|xxd|od|hexdump|strings|grep|egrep|fgrep|rg|ag|awk|sed|dd|view|source|\.'
    if printf '%s' "$CMD" | grep -qiE "(^|[;&|[:space:]])(${READ_VERBS})([[:space:]])" \
       && printf '%s' "$CMD" | grep -qiE "$SECRET_FILES" \
       && ! printf '%s' "$CMD" | grep -qiE "$SECRET_ALLOW"; then
      block "reads a secret file's contents ('$CMD')"
    fi

    # Bare `< .env` style redirection into stdout/reader.
    if printf '%s' "$CMD" | grep -qiE '<[[:space:]]*[^|&;<>[:space:]]*\.env([[:space:]]|$)' \
       && ! printf '%s' "$CMD" | grep -qiE "$SECRET_ALLOW"; then
      block "redirects a secret file ('$CMD')"
    fi
    ;;
esac

exit 0
