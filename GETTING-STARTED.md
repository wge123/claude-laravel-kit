# Getting Started

A path through the kit so you're productive on day one and not drowning in 44
skills. Install, harden, then graduate from single tools to the full pipeline.

## 1. Install (10 minutes)

```bash
# from the kit root
cp -R skills/*    ~/.claude/skills/
cp -R agents/*    ~/.claude/agents/
cp -R workflows/* ~/.claude/workflows/
cp -R commands/*  ~/.claude/commands/

# safety hooks — do this BEFORE any autonomous session
mkdir -p ~/.claude/hooks
cp -R hooks/*.sh hooks/lib ~/.claude/hooks/
chmod +x ~/.claude/hooks/*.sh ~/.claude/hooks/lib/json.sh
sh hooks/test-hooks.sh          # expect "30 passed, 0 failed"
```

Then merge the `hooks` block from `hooks/settings.hooks.json` into
`~/.claude/settings.json`, and merge the permission allowlist below. Restart
Claude Code.

## 2. Harden each repo (5 min/repo)

Before you let Claude grind unattended in a repo, run **`/hook-hunt`** in it. It
audits the repo's real hazards (secret files, migrations, deploy paths) and
writes `HOOKS-PROPOSAL.md` telling you exactly which guards to enable. The three
shipped hooks (secrets, migrations, production) are the baseline; hook-hunt tells
you what else that specific repo needs.

Also drop a `CLAUDE.md` in the repo root — copy `templates/CLAUDE.md.example` and
fill in the repo's real run/test commands and conventions. This is the single
highest-leverage file: it's how Claude learns your stack without you re-explaining
each session.

## 3. First week — start small

| Day | Use | Why |
|---|---|---|
| 1 | `laravel-patterns`, `laravel-security` (auto-trigger as you code) | Get idiomatic Laravel suggestions with no ceremony |
| 1 | `/smart-commit` | Logical, well-scoped commits from your working tree |
| 2 | `/code-review` on a branch | See the review loop before trusting it on autopilot |
| 3 | `light-plan` then implement by hand | A plan artifact without the full pipeline |
| 4 | `laravel-tdd` + `laravel-verification` | Red-green-verify on a real feature |
| 5 | Run the `laravel-branch-review` workflow before a PR | Multi-lens review, findings verified |

## 4. Graduate — the full pipeline

Once you trust the pieces, **`/full-pipeline "<what you want>"`** chains them:
it routes your input by maturity (a vague idea → brainstorming; a rough ask →
prompt-optimizer; a clear ask → straight to planning; an already-written plan →
straight to review), then plans, adversarially reviews, implements via autopilot,
verifies, and closes with a plain-English change log next to the plan file.

- Half-formed idea? `/full-pipeline "not sure how to stop double-booking crew — warn? block?"`
- Clear feature? `/full-pipeline "Add CrewBudgetSummaryService aggregating job cost by crew, paginated, validated against the legacy report"`
- Small & well-defined? add `--quick`.

## 5. Recommended permission allowlist

Add these to the `permissions.allow` array in `~/.claude/settings.json` so a
Laravel session doesn't prompt you on every safe command. (The safety hooks still
block the dangerous forms — e.g. `artisan migrate` is denied even though
`artisan` is allowed here.)

```json
{
  "permissions": {
    "allow": [
      "Bash(php artisan:*)",
      "Bash(composer:*)",
      "Bash(./vendor/bin/pest:*)",
      "Bash(./vendor/bin/phpunit:*)",
      "Bash(./vendor/bin/pint:*)",
      "Bash(./vendor/bin/phpstan:*)",
      "Bash(npm run:*)",
      "Bash(npm test:*)",
      "Bash(git status:*)",
      "Bash(git diff:*)",
      "Bash(git log:*)",
      "Bash(php artisan test:*)"
    ]
  }
}
```

Keep `artisan migrate`, deploys, and secret reads OUT of the allowlist — let the
hooks be the wall. Tighten or loosen to taste; `/fewer-permission-prompts` (built
into Claude Code) can mine your transcripts and suggest more.

## Where things live

- **skills/** — auto-trigger on relevant work, or invoke with `/<name>`. See the main README for the full annotated list.
- **agents/** — specialists Claude dispatches (reviewers, autopilot, etc.).
- **workflows/** — multi-agent orchestration; run via the Workflow tool ("run the laravel-branch-review workflow").
- **commands/** — `/`-prefixed shortcuts.
- **hooks/** — the safety net. Read `hooks/README.md`.
- **BITBUCKET.md** — if your repos are on Bitbucket, read this first (Claude defaults to GitHub).
