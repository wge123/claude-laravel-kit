---
name: blueprint
description: >-
  Turn a one-line objective into a step-by-step construction plan for
  multi-session, multi-agent engineering projects. Each step has a
  self-contained context brief so a fresh agent can execute it cold.
  Includes adversarial review gate, dependency graph, parallel step
  detection, anti-pattern catalog, and plan mutation protocol.
  TRIGGER when: user requests a plan, blueprint, or roadmap for a
  complex multi-PR task, or describes work that needs multiple sessions.
  DO NOT TRIGGER when: task is completable in a single PR or fewer
  than 3 tool calls, or user says "just do it".
origin: community
---

# Blueprint — Construction Plan Generator

Turn a one-line objective into a step-by-step construction plan that any coding agent can execute cold.

## When to Use

- Breaking a large feature into multiple PRs with clear dependency order
- Planning a refactor or migration that spans multiple sessions
- Coordinating parallel workstreams across sub-agents
- Any task where context loss between sessions would cause rework

**Do not use** for tasks completable in a single PR, fewer than 3 tool calls, or when the user says "just do it."

## How It Works

Blueprint runs a 5-phase pipeline:

1. **Research** — Pre-flight checks (git, gh auth, remote, default branch), then reads project structure, existing plans, and memory files to gather context.
2. **Design** — Breaks the objective into one-PR-sized steps (3–12 typical). Assigns dependency edges, parallel/serial ordering, model tier (strongest vs default), and rollback strategy per step.
3. **Draft** — Writes a self-contained Markdown plan file to `plans/`. Use `template.md` as the document-level shell (header, dependency graph, parallel groups, review record, change log) and `templates/plan-skeleton.md` for each step block inside it (context brief, task list, verification commands, exit criteria, rollback) — so a fresh agent can execute any step without reading prior steps.
4. **Review** — Delegates adversarial review to a strongest-model sub-agent (e.g., Opus) against the checklist and anti-pattern catalog in `reference.md`. Fixes all critical findings before finalizing.
5. **Register** — Saves the plan, updates memory index, and presents the step count and parallelism summary to the user.

Blueprint detects git/gh availability automatically. With git + GitHub CLI, it generates full branch/PR/CI workflow plans. Without them, it switches to direct mode (edit-in-place, no branches).

## Examples

### Basic usage

```
/blueprint myapp "migrate database to PostgreSQL"
```

Produces `plans/myapp-migrate-database-to-postgresql.md` with steps like:
- Step 1: Add PostgreSQL driver and connection config
- Step 2: Create migration scripts for each table
- Step 3: Update repository layer to use new driver
- Step 4: Add integration tests against PostgreSQL
- Step 5: Remove old database code and config

### Multi-agent project

```
/blueprint chatbot "extract LLM providers into a plugin system"
```

Produces a plan with parallel steps where possible (e.g., "implement Anthropic plugin" and "implement OpenAI plugin" run in parallel after the plugin interface step is done), model tier assignments (strongest for the interface design step, default for implementation), and invariants verified after every step (e.g., "all existing tests pass", "no provider imports in core").

## Batch Mode (Directory Input)

When the argument is a **directory path** instead of a file or objective string, switch to batch mode. All plans are written to a **subfolder** inside `plans/` derived from the source directory name, so the entire batch output is in one place and can be passed directly to `/blueprint-review`.

1. **Discover** — Use Glob to find all `*.md` files in the directory (e.g., `group-*.md` from a UI inventory audit).
2. **Determine output folder** — Derive a subfolder name from the source directory (e.g., `code-review/reviews/ui-inventory/` → `plans/ui-inventory/`). Create the subfolder with `mkdir -p`.
3. **Report** — List the files found and confirm the plan: "Found N files, will create N blueprints in `plans/[subfolder]/`."
4. **Dispatch** — Launch one Agent per file using the Agent tool, all in parallel. Each agent runs the full 5-phase blueprint pipeline independently on its assigned file. Do NOT use `isolation: "worktree"` — each agent writes to a uniquely-named file in the output folder, so there are no conflicts, and worktrees cause files to be lost on cleanup.
5. **Collect** — Wait for all agents to complete. Report which succeeded and which failed.
6. **Summary** — List all plan files created and print the output folder path so the user can pass it directly to `/blueprint-review`.

**Output folder convention:**
- Source: `code-review/reviews/ui-inventory/` → Output: `plans/ui-inventory/`
- Source: `code-review/reviews/bootstrap-audit/` → Output: `plans/bootstrap-audit/`
- The subfolder name is the last path component of the source directory.

**Agent prompt template for each file:**
```
You are running the blueprint skill on a single input file. Read the file at [PATH] and treat its content as your objective — it describes UI components to standardize with proposed specs.

Run the full blueprint pipeline:
1. Research — read project structure, existing plans, git state
2. Design — break the work into one-PR-sized steps (3-12 typical)
3. Draft — write the plan to [OUTPUT_FOLDER]/[slug].md with self-contained context briefs per step
4. Review — perform adversarial review against the checklist
5. Register — save the plan

The plan filename should be derived from the source file (e.g., group-button-styles.md → [OUTPUT_FOLDER]/button-styles.md).
Write ALL plan files to [OUTPUT_FOLDER]/ — do not write to the top-level plans/ directory.
```

**Parallel limits:** Launch up to 4 agents concurrently. If there are more files than 4, queue the remainder.

### Examples

```
/blueprint code-review/reviews/ui-inventory/    # Batch → plans/ui-inventory/*.md
/blueprint-review plans/ui-inventory/            # Review the batch output

/blueprint plans/some-brief.md                   # Single: blueprints one file
/blueprint myapp "migrate to PostgreSQL"          # Single: blueprints from objective string
```

## Key Features

- **Batch mode** — Pass a directory to blueprint all files in parallel. Each agent writes to its own output file in the batch subfolder — no worktrees, no isolation needed.
- **Cold-start execution** — Every step includes a self-contained context brief. No prior context needed.
- **Adversarial review gate** — Every plan is reviewed by a strongest-model sub-agent against the checklist and anti-pattern catalog in `reference.md`, covering completeness, dependency correctness, and anti-pattern detection.
- **Branch/PR/CI workflow** — Built into every step. Degrades gracefully to direct mode when git/gh is absent.
- **Parallel step detection** — Dependency graph identifies steps with no shared files or output dependencies (rules in `reference.md`).
- **Plan mutation protocol** — Steps can be split, inserted, skipped, reordered, or abandoned with formal protocols and audit trail (`reference.md` "Plan mutation protocol").
- **Zero runtime risk** — Markdown-first skill. Beyond the optional structural-check script (`scripts/validate.sh`, read-only, never edits the plan), the repository is `.md` files only — no hooks, no `package.json`, no build step. Nothing runs on install or invocation beyond Claude Code's native Markdown skill loader and that one opt-in validation script.

## Bundled resources

- **`template.md`** — the document-level skeleton for a plan file (header, mode, pre-flight findings, dependency graph, parallel groups, review record, change log). Read/copy this at Draft time.
- **`templates/plan-skeleton.md`** — the per-step block structure (ID, Depends on/Blocks, parallel group, model tier, context brief, tasks, verification, exit criteria, rollback). One block per step, dropped into `template.md`'s Steps section.
- **`reference.md`** — the decision rules behind the workflow: model tier assignment table, dependency-graph/parallel-group conventions, the full anti-pattern catalog and review checklist, the plan mutation protocol (split/insert/skip/reorder/abandon), pre-flight check list, and batch-mode edge cases. Read this during Design and Review — SKILL.md only sketches what these are.
- **`examples/sample.md`** — one complete two-step plan ("add rate limiting to /api/export") showing the full document shape end to end, including a filled review record. Read this if it's faster to copy-and-adapt than to assemble from the templates.
- **`scripts/validate.sh <plan.md>`** — structural check (required sections, header fields, per-step required fields, checkbox usage, vague-exit-criteria red flags). Run it against the drafted plan before Review, and again after any mutation.

## Installation

This skill ships with Everything Claude Code. No separate installation is needed when ECC is installed.

### Full ECC install

If you are working from the ECC repository checkout, verify the skill is present with:

```bash
test -f skills/blueprint/SKILL.md
```

To update later, review the ECC diff before updating:

```bash
cd /path/to/everything-claude-code
git fetch origin main
git log --oneline HEAD..origin/main       # review new commits before updating
git checkout <reviewed-full-sha>          # pin to a specific reviewed commit
```

### Vendored standalone install

If you are vendoring only this skill outside the full ECC install, copy the reviewed file from the ECC repository into `~/.claude/skills/blueprint/SKILL.md`. Vendored copies do not have a git remote, so update them by re-copying the file from a reviewed ECC commit rather than running `git pull`.

## Requirements

- Claude Code (for `/blueprint` slash command)
- Git + GitHub CLI (optional — enables full branch/PR/CI workflow; Blueprint detects absence and auto-switches to direct mode)

## Source

Inspired by antbotlab/blueprint — upstream project and reference design.
