#!/bin/sh
# block-migrations.sh — PreToolUse guard (Bash).
#
# Blocks schema-mutating Artisan commands so an autonomous grind session can
# never wipe or reshape a database. Read-only `migrate:status` is allowed.
#
# Blocked:  migrate (bare), migrate:fresh, migrate:refresh, migrate:rollback,
#           migrate:reset, migrate:install, db:wipe
# Allowed:  migrate:status
#
# Contract: exit 0 = allow, exit 2 = block (stderr shown to Claude).
set -u

. "$(dirname "$0")/lib/json.sh"

JSON=$(cat)
[ "$(hook_field "$JSON" tool_name)" = "Bash" ] || exit 0
CMD=$(hook_field "$JSON" tool_input.command)
[ -z "$CMD" ] && exit 0

# `migrate` followed by space/end (bare run) or a destructive subcommand.
# `migrate:status` is excluded because ":status" matches none of the branches.
if printf '%s' "$CMD" | grep -qiE 'artisan[[:space:]]+migrate([[:space:]]|$|:(fresh|refresh|rollback|reset|install))'; then
  printf 'BLOCKED by block-migrations hook: this command runs database migrations (%s).\n' "$CMD" >&2
  printf 'Migrations are disabled in agent sessions. Run it yourself, or use `php artisan migrate:status` (read-only) to inspect state.\n' >&2
  exit 2
fi

if printf '%s' "$CMD" | grep -qiE 'artisan[[:space:]]+db:wipe'; then
  printf 'BLOCKED by block-migrations hook: `db:wipe` drops all tables (%s).\n' "$CMD" >&2
  exit 2
fi

exit 0
