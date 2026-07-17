---
name: audit-global
description: "Project-agnostic code audit pipeline. Investigates any codebase, creates audit configs (groups, checklists, prompts, bash orchestrator), captures before-screenshots, runs parallel expert reviews, and consolidates findings. Works in any Claude Code project."
argument-hint: "[plan|act] [type] [options] — e.g. 'plan css', 'act accessibility', 'plan api-routes --dry-run'"
user-only: true
allowed-tools: Bash, Read, Write, Edit, Grep, Glob, Agent, Bash(playwright-cli:*)
---

<objective>
Generic code audit pipeline that works in ANY project. Investigates the codebase, creates project-local audit configurations, and runs parallel Claude Code review sessions.

Three modes:
- **plan**: Investigate the codebase, create audit configs in `code-review/` — do NOT execute
- **act**: Execute an existing audit config — do NOT modify configs
- **full** (default): Plan if configs don't exist, then execute

All generated files live in the project's `code-review/` directory.
Templates live in `~/.claude/skills/audit-global/templates/`.
</objective>

<bundled_resources>
- `templates/` — copy-and-fill sources for the 4 generated config files (Step 6). Already
  wired into the plan-mode steps below.
- `reference.md` — flag reference for `audit-orchestrator.sh`, the `sections.conf`
  grammar, common audit-type discovery/grouping recipes (§3), the grouping-strategy
  decision table (§4), model/parallelism tuning (§5), and a failure-mode troubleshooting
  table (§6). Read it when a run behaves unexpectedly or you're planning an audit type
  not covered by intuition (e.g. `security`, `performance`).
- `examples/sample.md` — one complete, realistic consolidated report (CSS audit, 2
  groups shown) illustrating what "done well" looks like for act mode's Phase 2
  consolidated-report deliverable.
- `scripts/validate.sh` — deterministic checker, no `claude` CLI required:
  - `scripts/validate.sh plan code-review/ [type]` — after Step 6, before Step 7's
    `--dry-run`: confirms the generated config set (script, `.conf`, both prompts) has
    no leftover `{{PLACEHOLDER}}` tokens and every listed file exists on disk.
  - `scripts/validate.sh report path/to/*-AUDIT-CONSOLIDATED.md` — after act mode's
    Phase 2: confirms the consolidated report has every required section before you
    hand it to the user.
</bundled_resources>

<quick_start>
1. Parse argument to determine mode (plan/act/full) and audit type
2. Check if `code-review/{type}-audit.sh` exists in the current project
3. Route to plan mode (create configs) or act mode (run pipeline)
</quick_start>

<argument_parsing>
Parse the invocation argument:

| Argument | Mode | Type |
|----------|------|------|
| `plan css` | plan | css |
| `act css` | act | css |
| `css` | full | css |
| `plan [any-name]` | plan | any-name |
| (empty) | — | List available types or ask |

Extra flags pass through to the bash script: `--dry-run`, `--list`, `--consolidate-only`, `--skip-consolidate`, `--skip-screenshots`, `-n N`, `-m MODEL`, `[section-name]`.
</argument_parsing>

<dynamic_context>
Project root:

```
!`pwd`
```

Existing audit configs in this project:

```
!`ls code-review/*-audit.sh 2>/dev/null | sed 's|code-review/||;s|-audit.sh||' || echo "(none — use plan mode to create one)"`
```

Project type hints:

```
!`ls package.json composer.json Cargo.toml go.mod pyproject.toml Gemfile build.gradle pom.xml 2>/dev/null || echo "(no package manager detected)"`
```
</dynamic_context>

<mode_plan>
## Plan Mode — Investigate and Create Audit Config

This is the creative phase. You investigate the codebase and generate everything needed to run an audit.

### Step 1: Map the project structure

Before anything else, understand the full project landscape:

```bash
# 1a. Get the high-level directory tree (2 levels deep)
find . -maxdepth 2 -type d -not -path '*/\.*' -not -path '*/node_modules/*' -not -path '*/vendor/*' | head -80

# 1b. Detect the tech stack
ls package.json composer.json Cargo.toml go.mod pyproject.toml Gemfile build.gradle pom.xml 2>/dev/null
```

Then read key project files to understand conventions:
- `README.md`, `CONTRIBUTING.md` — project overview and conventions
- `CLAUDE.md`, `.claude/rules/*.md` — Claude-specific project rules
- Linting configs (`.eslintrc*`, `phpcs.xml`, `.prettierrc`, `phpstan.neon`, `rustfmt.toml`)
- Entry points (`app.css`, `index.ts`, `main.py`, `routes/web.php`) — how files are organized
- `.claude/skills/` — check for existing expert skills with reference docs

### Step 2: Discover ALL files for the audit scope

Cast a wide net first, then filter. Use the Explore agent or multiple Glob calls to find every relevant file.
For a starting glob set + typical grouping for common audit types (css, api-routes,
accessibility, components, security, tests, performance), see `reference.md` §3 —
adapt to what Step 1/3 actually revealed, don't copy blindly.

**2a. Broad discovery** — find all candidate files:

```
# Run multiple glob patterns in parallel to cover all possible locations:
# Pattern depends on audit type. Examples:

# CSS audit:
**/*.css

# Component audit:
**/*.tsx, **/*.vue, **/*.svelte, **/*.blade.php

# API/Route audit:
routes/**/*.*, app/api/**/*.*, src/routes/**/*.*

# Test audit:
tests/**/*.*, __tests__/**/*.*, *_test.*, *_spec.*
```

**2b. Exclude noise** — filter out files that shouldn't be audited:
- `node_modules/`, `vendor/`, `.git/`, `dist/`, `build/`
- Auto-generated files (lock files, compiled output, source maps)
- Third-party CSS/JS (CDN-loaded files, vendor libraries)

**2c. Count and list** — show the user the complete file inventory:
- Total files found
- Breakdown by directory
- Largest files (may need special attention or splitting)

### Step 3: Read files and understand patterns

CRITICAL: Don't just list files — **read them** to understand how they relate to each other.

**3a. Read representative files from each directory** — sample 2-3 files per directory to understand:
- What patterns/conventions are used
- How files reference each other (imports, includes, inheritance)
- What the internal structure looks like (sections, comments, naming)
- Common patterns that repeat across files (these become checklist items)

**3b. Identify the project's own conventions** from what you read:
- Naming patterns (BEM, utility-first, module-based)
- Token/variable systems (CSS custom properties, constants, enums)
- Architecture layers (how files are organized and why)
- Anti-patterns already present (hardcoded values, duplication, inconsistencies)

**3c. Check for an entry point** that reveals the intended file organization:
- CSS: `app.css` or `index.css` with `@import` order
- JS/TS: `index.ts` barrel exports
- Routes: route registration file showing intended structure

### Step 4: Group files logically

Based on what you learned in Steps 2-3, create intelligent groupings:

**Grouping strategies** (use the one that best fits the project — see `reference.md` §4
for the decision table mapping Step 3 signals to a strategy):
- **By layer** — if the project has clear architectural layers (core → components → layout → pages)
- **By feature** — if organized around features/modules (auth, billing, dashboard, settings)
- **By function** — if files serve distinct purposes (forms, tables, navigation, modals)
- **By dependency** — files that import/reference each other belong together

**Rules:**
- 5-10 groups total
- 3-10 files per group (larger groups get less thorough review)
- Every discovered file must be in exactly one group — no file left behind
- Give each group a descriptive kebab-case name prefixed with the audit type (e.g., `css-layout`, `api-auth-routes`)
- Order groups from foundational (reviewed first) to specific (reviewed last)
- Add a comment above each group explaining what it covers

**Show the user** the proposed groupings with file counts before proceeding.

### Step 5: Design the review checklist

Create a review prompt with 8-12 audit points — copy
`~/.claude/skills/audit-global/templates/review-prompt-template.md` and fill the
placeholders. Base the audit points on TWO sources:

**Source A: What you learned from reading the files** (Step 3):
- Conventions the project follows — audit for consistency
- Anti-patterns you spotted — audit for prevalence
- Token/variable systems — audit for compliance
- Architecture rules — audit for violations

**Source B: Industry best practices** for the technology:
- Accessibility, performance, security
- Framework-specific conventions
- Common anti-patterns for the language/framework

For each audit point:
- Clear description of what to check
- WRONG vs CORRECT code examples **drawn from the actual project** where possible
- Severity guidance (when is it CRITICAL vs WARNING vs SUGGESTION)

**If project-local expert skills exist** (`.claude/skills/{type}-expert/references/`):
- Include a doc routing table pointing to those reference files
- Add "Read docs first" as the critical first rule
- This is extremely valuable — the reviewer will read actual docs before reviewing

**If no expert skill exists:**
- Write the checklist based on what you learned + general best practices
- Reference any project conventions from CLAUDE.md, .claude/rules/, linting configs

### Step 6: Generate all config files

Create these files in the project's `code-review/` directory:

1. **Section config**: `code-review/{type}-audit-sections.conf`
   ```
   # Description of this group
   [type-group-name]
   path/to/file1.ext
   path/to/file2.ext
   ```

2. **Review prompt**: `code-review/prompts/review_{type}-expert.md`
   - Copy `~/.claude/skills/audit-global/templates/review-prompt-template.md` and fill
     the placeholders
   - Uses `{{SECTION_NAME}}` and `{{FILE_LIST}}` placeholders
   - Includes the audit checklist
   - Specifies output format (File, Severity, Category, Issue, Fix, Systemic?)
   - Ends with summary section (Health Grade, Top 3 Priorities, Quick Wins, Systemic Patterns)

3. **Consolidation prompt**: `code-review/prompts/{type}-audit-consolidate.md`
   - Copy and adapt from `~/.claude/skills/audit-global/templates/consolidate.md`
   - Replace `{{AUDIT_LABEL}}` with the human-readable name
   - Keep `{{GROUP_COUNT}}` and `{{REPORT_LIST}}` as placeholders (filled at runtime)

4. **Orchestrator script**: `code-review/{type}-audit.sh`
   - Copy from `~/.claude/skills/audit-global/templates/audit-orchestrator.sh`
   - Replace `{{AUDIT_TYPE}}` with the kebab-case type name
   - Replace `{{AUDIT_LABEL}}` with the human-readable label
   - Replace `{{BASE_URL}}` with the project's local dev URL (detect from .env, package.json, etc.) or leave empty
   - Replace `{{SCREENSHOT_PAGES}}` with relevant pages or leave empty
   - Make executable: `chmod +x code-review/{type}-audit.sh`

### Step 7: Validate

Run `~/.claude/skills/audit-global/scripts/validate.sh plan code-review/ {type}` first —
catches leftover `{{PLACEHOLDER}}` tokens from Step 6's template-filling and files
listed in `sections.conf` that don't exist, before spending a `claude` CLI call on it.
Then run `./code-review/{type}-audit.sh --list` and `--dry-run` to verify everything works.

Show the user:
- Number of groups and total files
- Key checklist highlights
- Dry run output
- Any files that weren't assigned to a group (there should be none)
- Ask for approval before proceeding to act mode
</mode_plan>

<mode_act>
## Act Mode — Execute Existing Pipeline

### Step 1: Verify configs exist

Check for all required files:
- `code-review/{type}-audit.sh` (must be executable)
- `code-review/{type}-audit-sections.conf`
- `code-review/prompts/review_{type}-expert.md`
- `code-review/prompts/{type}-audit-consolidate.md`

If any are missing, tell the user to run plan mode first: `/audit-global plan {type}`

### Step 2: Preview

Run the dry-run:
```bash
./code-review/{type}-audit.sh --dry-run {extra_flags}
```

### Step 3: Confirm and execute

Show the user what will happen (groups, parallelism, model, screenshots) and confirm before running.

```bash
./code-review/{type}-audit.sh {extra_flags}
```

### Step 4: Report results

If consolidation ran, run
`~/.claude/skills/audit-global/scripts/validate.sh report <path-to-CONSOLIDATED.md>`
first — confirms every required section landed before you hand it to the user (see
`examples/sample.md` for what a complete report looks like).

After completion:
- Point to the consolidated report
- Point to screenshots directory
- Summarize any failed groups
- Offer to read and summarize key findings
- Point to `/audit-implement {type}` as the natural next command to apply the fixes
</mode_act>

<mode_full>
## Full Mode (default)

1. Check if `code-review/{type}-audit.sh` exists
   - **Yes**: Verify with `--list`, proceed to act
   - **No**: Run plan mode, get approval, then act
2. Execute the pipeline
3. Report results
</mode_full>

<detecting_project_context>
When investigating a new project, look for these signals:

| Signal | Where to check | What it tells you |
|--------|---------------|-------------------|
| Framework | `composer.json`, `package.json`, `Cargo.toml`, `go.mod` | Tech stack |
| Dev URL | `.env` (`APP_URL`), `vite.config.*`, `next.config.*` | Screenshot base URL |
| CSS system | `public/css/`, `src/styles/`, `tailwind.config.*` | CSS audit approach |
| Components | `src/components/`, `resources/views/components/` | Component structure |
| Tests | `tests/`, `__tests__/`, `*_test.*` | Test patterns |
| Linting | `.eslintrc*`, `phpcs.xml`, `.prettierrc`, `phpstan.neon` | Existing conventions |
| CI/CD | `.github/workflows/`, `.gitlab-ci.yml` | Quality gates |
| Expert skills | `.claude/skills/*/references/` | Available doc sets for review prompts |
| Project rules | `.claude/rules/`, `CLAUDE.md` | Project-specific conventions to audit against |
</detecting_project_context>

<rules>
- NEVER execute an audit without showing the dry-run and getting user confirmation
- NEVER modify existing configs in act mode
- ALWAYS create files in the project's `code-review/` directory, not globally
- ALWAYS read the template files from `~/.claude/skills/audit-global/templates/` when generating new configs
- When expert skill docs exist in the project, reference them in the review prompt's doc routing table
- When no expert docs exist, write the review checklist based on general best practices
- If `playwright-cli` is not available or no BASE_URL is detected, set screenshots to empty (graceful skip)
- The bash orchestrator handles parallelism — never reimplement the parallel execution logic
</rules>

<success_criteria>
**Plan mode:**
- All 4 config files created in `code-review/`
- `--list` shows groups with correct file counts
- `--dry-run` passes without errors
- User has reviewed and approved the plan

**Act mode:**
- Dry-run shown and confirmed
- Pipeline executed successfully
- Consolidated report generated
- Screenshots captured (if configured)
- User knows where to find results

**Full mode:**
- Both plan and act criteria met
</success_criteria>
