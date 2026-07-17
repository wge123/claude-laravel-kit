#!/bin/sh
# block-production.sh — PreToolUse guard (Bash).
#
# Blocks commands that target a production environment. Production is
# inherently site-specific, so the DEFAULT patterns catch the universal
# tells (--env=production, APP_ENV=production, .env.production) and you are
# expected to ADD YOUR OWN in EXTRA_PROD_PATTERNS below (deploy tooling,
# prod hostnames, SSH targets).
#
# Contract: exit 0 = allow, exit 2 = block (stderr shown to Claude).
set -u

. "$(dirname "$0")/lib/json.sh"

JSON=$(cat)
[ "$(hook_field "$JSON" tool_name)" = "Bash" ] || exit 0
CMD=$(hook_field "$JSON" tool_input.command)
[ -z "$CMD" ] && exit 0

# ── Universal production tells (leave these on) ─────────────────────────────
PROD_PATTERNS='--env[= ]production|APP_ENV=production|\.env\.production|--environment[= ]production'

# ── EDIT ME: your project's production surfaces ─────────────────────────────
# Examples — uncomment/adapt to match how YOUR team deploys:
#   EXTRA_PROD_PATTERNS='vapor deploy production|dep deploy production|forge |envoyer|ssh [^ ]*@prod|heroku .* -a [^ ]*-production'
EXTRA_PROD_PATTERNS=''

ALL="$PROD_PATTERNS"
[ -n "$EXTRA_PROD_PATTERNS" ] && ALL="$ALL|$EXTRA_PROD_PATTERNS"

if printf '%s' "$CMD" | grep -qiE -- "$ALL"; then
  printf 'BLOCKED by block-production hook: this command targets production (%s).\n' "$CMD" >&2
  printf 'Production actions are disabled in agent sessions. Run it yourself if you really mean to, or adjust hooks/block-production.sh.\n' >&2
  exit 2
fi

exit 0
