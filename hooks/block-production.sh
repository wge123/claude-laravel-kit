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

# ── Your project's production surfaces ──────────────────────────────────────
# Pre-filled for Laravel Forge: blocks deploys, server SSH, and destructive
# site/database ops, plus Forge HTTP deploy-hook URLs. Read-only Forge CLI calls
# (`forge site:list`, `forge server:list`) stay allowed.
# Adjust or extend for your setup — other examples:
#   vapor deploy production | dep deploy production | envoyer | heroku .* -a [^ ]*-production
EXTRA_PROD_PATTERNS='forge[[:space:]]+(deploy|ssh|server:switch|site:remove|database:delete)|forge\.laravel\.com/[^[:space:]]*/deploy|ssh[[:space:]]+forge@'

ALL="$PROD_PATTERNS"
[ -n "$EXTRA_PROD_PATTERNS" ] && ALL="$ALL|$EXTRA_PROD_PATTERNS"

if printf '%s' "$CMD" | grep -qiE -- "$ALL"; then
  printf 'BLOCKED by block-production hook: this command targets production (%s).\n' "$CMD" >&2
  printf 'Production actions are disabled in agent sessions. Run it yourself if you really mean to, or adjust hooks/block-production.sh.\n' >&2
  exit 2
fi

exit 0
