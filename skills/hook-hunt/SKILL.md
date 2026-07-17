---
name: hook-hunt
description: >-
  Audit a repository's risk surface and propose a tailored set of Claude Code
  safety hooks, written to HOOKS-PROPOSAL.md for a human to review and install.
  Finds secret files, destructive commands, deploy/production paths, and
  existing hook gaps, then recommends concrete PreToolUse guards (starting from
  the kit's shipped env/migrations/production hooks). ADVISORY — it proposes and
  writes a plan, it never edits settings.json or installs anything itself.
  TRIGGER when: user says "hook hunt", "/hook-hunt", "audit hooks", "what hooks
  should I set up", "harden this repo for agents", or is about to run
  autonomous/grind sessions in an unfamiliar repo.
  DO NOT TRIGGER when: the user wants a hook actually installed (edit
  settings.json directly), or wants a non-safety hook authored (that's a
  different job).
origin: custom
category: Build, debug & verify
---

# Hook Hunt — Propose Safety Hooks for a Repo

Before you let Claude grind autonomously in a repo, know what it could break.
This skill inventories the repo's real hazards and produces a reviewable
`HOOKS-PROPOSAL.md`: which guards to turn on, why, and the exact config to paste.

**It never installs anything.** Hooks change what Claude is allowed to do — that
decision stays with a human. The deliverable is the proposal file plus a summary.

## When to Use

- Onboarding a new repo you plan to run agents in
- Before a long unattended / autopilot session
- Auditing whether an existing hook set has gaps
- A teammate asks "is it safe to let Claude loose here?"

**Do not use** to author a non-safety hook, or to install hooks (edit
`settings.json` directly for that — this skill only recommends).

## Bundled Resources

- **template.md** — the exact `HOOKS-PROPOSAL.md` structure to emit.
- **reference.md** — the hazard catalog (what to grep for, per category) and the
  mapping from hazard → recommended guard.
- **examples/sample.md** — a worked proposal for a Laravel repo.
- **scripts/validate.sh** — structural check on a written proposal file.

## How It Works

### Step 1 — Detect the stack

Read `composer.json` / `package.json` / framework markers. Note the language,
framework (Laravel? Node? both?), and how the app is deployed if discoverable
(`vapor.yml`, `Envoy.blade.php`, `.forge`, `Dockerfile`, CI files). This shapes
which hazards are relevant.

### Step 2 — Inventory hazards (read-only)

Sweep the repo for the five hazard classes. Use the grep recipes in
`reference.md`; **read, never execute** anything you find. For each class,
record concrete evidence (file paths, line refs, command strings) — a proposal
without evidence is just boilerplate.

1. **Secrets at rest** — `.env*` (minus templates), key/cert files, `auth.json`,
   `credentials*`, `.netrc`, `.pgpass`, anything under a `secrets/` dir.
2. **Destructive DB commands** — `migrate`, `migrate:fresh`, `db:wipe`,
   `db:seed`, raw `DROP`/`TRUNCATE` in scripts, seeders that truncate.
3. **Production / deploy paths** — deploy scripts, `--env=production` usages,
   prod hostnames in config, `vapor deploy`, `forge`, `ssh …@…` in Makefiles.
4. **Irreversible/outbound actions** — scripts that email/charge/post to real
   APIs, `rm -rf`, force-push git aliases, queue workers hitting live services.
5. **Existing hook coverage** — read `.claude/settings.json` and
   `~/.claude/settings.json` (if asked): what's already guarded, so the proposal
   only fills gaps and never double-wires a matcher.

### Step 3 — Map hazards to guards

For each hazard found, pick the guard that neutralizes it (`reference.md` has the
table). The kit's three shipped hooks cover the common cases; recommend them
first (with any repo-specific pattern edits), then propose new guards only for
hazards they don't cover. Every recommendation carries: the hazard evidence, the
matcher, the script (or a pointer to the shipped one), and the paste-in
`settings.json` fragment.

### Step 4 — Write the proposal

Write `HOOKS-PROPOSAL.md` at the repo root following `template.md`. Rank
recommendations **must-have → nice-to-have**, and include an explicit "already
covered / skipped and why" section so the human sees what you *didn't* propose.
Run `scripts/validate.sh HOOKS-PROPOSAL.md`.

### Step 5 — Summarize and stop

Print: stack detected, count of hazards by class, the top 3 must-have guards, and
the proposal path. Then **stop** — installing is the human's call. Offer to wire
the approved subset into `settings.json` as an explicit next step if they say go.

## Guardrails

- **Read-only inventory.** Never run a hazardous command to "confirm" it — seeing
  it in a script is confirmation enough.
- **Evidence or it doesn't ship.** Every recommendation names the file/line/command
  that justifies it. No speculative guards.
- **Don't over-guard.** A hook on every tool call makes the agent useless and
  trains the user to disable hooks. Propose the smallest set that covers the real
  hazards; say what you deliberately left unguarded.
- **Start from the shipped three.** Don't reinvent env/migration/production
  guards — reference `hooks/` and only add what's genuinely repo-specific.

## Trigger Patterns

- "hook hunt", "/hook-hunt", "audit hooks for this repo"
- "what hooks should I set up before running agents here"
- "harden this repo for autonomous sessions"

## Do Not Trigger

- User wants a hook installed now (edit `settings.json`)
- User wants a non-safety automation hook authored
- User wants a full security audit of app code (that's `security-review`)
