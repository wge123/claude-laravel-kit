# Safety Hooks

PreToolUse guards that make autonomous / "grind" sessions safe to hand off. They
intercept tool calls **before** they run and block the dangerous ones, so an
agent working unattended can't leak secrets, run migrations, or touch production.

These are a **safety net, not a sandbox.** They stop the obvious mistakes; they
are not an access-control boundary. Don't hand an untrusted agent the keys and
rely on these alone.

## What ships

| Hook | Matcher | Blocks | Still allows |
|---|---|---|---|
| `block-secret-access.sh` | Read, Edit, Write, Bash | Reading/editing `.env`, private keys (`*.pem`, `*.key`, `id_rsa`…), `auth.json`, `.netrc`, `.pgpass`, `credentials`; `cat`/`grep`/`head` of those; `printenv` / bare `env` dumps | `.env.example` & friends, `cp .env.example .env`, normal source files |
| `block-migrations.sh` | Bash | `artisan migrate` (bare), `migrate:fresh/refresh/rollback/reset/install`, `db:wipe` | `migrate:status` (read-only), `make:*`, `test` |
| `block-production.sh` | Bash | `--env=production`, `APP_ENV=production`, `.env.production`; **Forge** deploys/SSH/deploy-hooks/destructive ops | local/testing commands, read-only `forge site:list` |

Shared: `lib/json.sh` extracts fields from the hook's stdin JSON (uses `jq` if
present, else `php` — so it works out of the box on any Laravel machine).

## Install

1. Copy the scripts into your Claude config:
   ```bash
   mkdir -p ~/.claude/hooks
   cp -R hooks/*.sh hooks/lib ~/.claude/hooks/
   chmod +x ~/.claude/hooks/*.sh ~/.claude/hooks/lib/json.sh
   ```
2. Merge the `hooks` block from `settings.hooks.json` into `~/.claude/settings.json`
   (or a repo's `.claude/settings.json` for project-only scope). If a `hooks`
   key already exists, merge the arrays — don't overwrite.
3. Restart Claude Code (or `/hooks` to reload) and confirm they're listed.

**Project-scoped instead of global?** Keep the scripts in the repo (e.g.
`.claude/hooks/`) and change the `~/.claude/hooks` prefix in the settings snippet
to `$CLAUDE_PROJECT_DIR/.claude/hooks`.

## Verify

```bash
sh hooks/test-hooks.sh      # 30 assertions: blocks what it should, allows what it should
```

Live check: ask Claude to `cat .env` — it should come back blocked with the
hook's message. Ask it to `php artisan migrate` — same.

## Tune

- **Production patterns are pre-filled for Laravel Forge** (`forge deploy`,
  `forge ssh`, Forge HTTP deploy hooks, `ssh forge@…`, destructive
  `site:remove`/`database:delete`) plus the universal `--env=production` tells.
  Read-only Forge CLI calls (`forge site:list`) stay allowed. If you deploy some
  other way, edit `EXTRA_PROD_PATTERNS` in `block-production.sh`.
- **Add a secret filename?** Edit `SECRET_FILES` in `block-secret-access.sh`.
- **False positive?** Every block message tells Claude to ask you to run the
  command yourself. You can also loosen the pattern, or comment the hook out of
  `settings.json` for a session.

## How blocking works

Each script reads the tool-call JSON on stdin, decides, and exits: `0` = allow,
`2` = block with the stderr message shown to Claude (Claude then adapts instead
of retrying). This is the standard Claude Code PreToolUse contract — see
`/hooks` and the Claude Code hooks docs.

## Generate a tailored set

The kit's **hook-hunt** skill (`/hook-hunt`) audits a specific repo — finds its
secret files, dangerous scripts, and deploy paths — and writes a
`HOOKS-PROPOSAL.md` recommending exactly which guards to enable for that project,
starting from these three. Run it in each repo you want to harden.
