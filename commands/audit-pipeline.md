---
description: Run the full audit pipeline — review, implement, and verify — everything except commit
argument-hint: "[type] [options] — e.g. css, bootstrap, blade-alpine --critical-only"
allowed-tools: Skill(audit-global), Skill(audit-implement), Skill(audit-review), Agent, Bash, Read, Write, Edit, Grep, Glob, Bash(playwright-cli:*)
---

You are running the full audit pipeline for `$ARGUMENTS`. This chains three steps sequentially — audit, implement, review — stopping before commit so the user can inspect the result.

Parse the argument to extract:
- **type** — the audit type (first word: css, bootstrap, blade-alpine, etc.)
- **extra flags** — passed to the implement step (e.g. `--critical-only`, `--all`, `--no-suggestions`)

## Pipeline

### Step 1: Audit
Invoke the `audit-global` skill in act mode to run screenshots + parallel group reviews.

If the audit config doesn't exist yet (`code-review/{type}-audit.sh`), invoke the `audit-global` skill in full mode — it will investigate the codebase, create configs, then ask for confirmation before running.

Wait for completion before proceeding.

### Step 2: Implement
Invoke the `audit-implement` skill to spawn parallel agents that implement fixes from each group report.

Pass through any extra flags (e.g. `--critical-only`).

Wait for all agents to complete before proceeding.

### Step 3: Review
Invoke the `audit-review` skill to check the combined changes for redundancies, conflicts, regressions, and visual issues.

### Step 4: Report
Summarize the full pipeline:

```
## Pipeline Complete

**Type:** {type}
**Step 1 — Audit:** {N} groups reviewed
**Step 2 — Implement:** {N} fixes applied across {N} files
**Step 3 — Review:** {verdict — ready / minor issues / needs attention}

### Next Steps
- Review changes: `git diff`
- Commit: `/ship` or `/commit`
- Or fix review issues first
```
