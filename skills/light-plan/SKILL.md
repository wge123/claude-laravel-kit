---
name: light-plan
description: >-
  Lightweight implementation plan — reads the codebase and produces a structured
  plan file with objectives, acceptance criteria, scope, and risk areas. Faster
  than blueprint, no adversarial review or dependency graphs. Use when you need
  a plan artifact for post-flight but don't need a full multi-PR blueprint.
  TRIGGER when: user says "light plan", "quick plan", "plan this", or wants a
  plan before running post-flight without the full blueprint pipeline.
  DO NOT TRIGGER when: the task is multi-session or multi-PR (use blueprint instead).
origin: custom
---

# Light Plan — Quick Implementation Plan

Produce a structured plan file that captures intent, scope, and acceptance
criteria. Designed as the minimum viable plan that post-flight needs to
generate meaningful test steps.

## When to Use

- Before a manual implementation session (not using the full blueprint pipeline)
- When you want to run post-flight afterward but don't have a blueprint
- For single-session, single-PR work that still benefits from a plan artifact
- When the task is too small for blueprint but too large to wing it

**Do not use** for multi-session or multi-PR work — use blueprint instead.

## How It Works

### Step 1: Context Gathering

1. Read the user's objective (from the prompt, or ask if not provided)
2. Scan project structure — detect stack, read CLAUDE.md, check for conventions
3. Identify which files/routes/components will likely be touched
4. Check git status and current branch for context

### Step 2: Write the Plan

Write a single Markdown file to `.plans/light-plan-<slug>.md`, following the
structure in `template.md` (copy it, fill every placeholder, delete the
inline comments). See `examples/sample.md` for a complete filled example.

### Step 3: Confirm

Print the plan file path and a one-line summary. Don't dump the full plan
back — the user can read the file.

---

## Rules

- **Always write the file.** The whole point is creating an artifact that
  post-flight can read. Never skip the file and just print the plan.
- **Acceptance criteria must be testable.** Not "the page works" but
  "clicking Apply filters the table to show only matching rows." See
  reference.md "Writing testable acceptance criteria" for more good/bad pairs.
- **Manual test hints feed post-flight.** Write them as if a QA person
  will read them — concrete actions and expected outcomes.
- **Keep it short.** This is a light plan. If you're writing more than
  50 lines, you probably need blueprint instead — see reference.md
  "light-plan vs blueprint" if a task feels like it's outgrowing this format.
- **Use `.plans/` directory.** Create it if it doesn't exist. This is
  where post-flight looks for plans.

---

## Bundled resources

- **template.md** — the plan skeleton with inline fill-in comments. Copy it
  for Step 2 rather than freehanding the structure.
- **examples/sample.md** — one complete worked plan (Laravel Livewire
  drag-drop page). Read it if a placeholder in template.md is unclear.
- **reference.md** — read when: deciding light-plan vs blueprint, an
  acceptance criterion or manual test hint isn't coming out testable, the
  plan file isn't being found by post-flight, or you hit an edge case
  (no git repo, vague objective, mid-session scope change).
- **scripts/validate.sh** — run against a finished plan file
  (`scripts/validate.sh .plans/light-plan-<slug>.md`) before Step 3 to catch
  missing sections, vague acceptance criteria, or a misplaced file. It
  enforces the `.plans/light-plan-<slug>.md` naming/location convention, so
  running it directly on `examples/sample.md` correctly fails those two
  checks — see reference.md "Testing validate.sh against the bundled
  example" for how to dry-run it against that file's content.
