---
name: post-flight
description: >-
  Post-implementation verification: detects project type, runs build/lint/tests,
  reads the blueprint and git diff, then generates a concrete manual test plan.
  Use after autopilot or any large implementation session to verify the work.
  TRIGGER when: user says "post-flight", "verify the build", "what should I test",
  "did autopilot work", "check the implementation", or after autopilot completes.
  DO NOT TRIGGER when: user wants to run a single test command or use the verify
  skill for browser screenshots.
origin: custom
---

# Post-Flight — Implementation Verification

Verify that an implementation is mechanically sound, then generate a manual test
plan so the human knows exactly what to check.

## When to Use

- After autopilot finishes implementing features
- After a large manual implementation session
- Before opening a PR for substantial changes
- When you want confidence that nothing is broken before committing

## How It Works

Run a 5-phase pipeline. Phase 0 is a hard gate — without a plan, post-flight
cannot generate meaningful test steps.

---

### Phase 0: Plan Gate

Check for a plan artifact in these locations (in order):
1. `.plans/` — light plans and blueprint plans
2. `plans/` — blueprint output
3. `.autopilot/` — autopilot-generated plans

Look for the most recent `.md` file that matches the current branch name or
contains relevant objectives.

**If no plan is found:**
Stop and tell the user:

```
No plan found. Post-flight needs a plan to generate meaningful test steps.

Run one of these first:
  /light-plan "<objective>"  — quick plan for single-session work
  /blueprint "<objective>"   — full plan for multi-session work

Then re-run /post-flight.
```

Do not proceed to Phase 1 without a plan.

**If a plan is found:**
Read it and extract: objectives, acceptance criteria, scope, risk areas,
and manual test hints (if present). Continue to Phase 1.

---

### Phase 1: Project Detection

Detect the project type from its marker file (`composer.json`, `package.json`,
`go.mod`, `Cargo.toml`, `pyproject.toml`, `build.gradle`, ...) and determine
which build/test/lint commands to run — full table, per-stack extras (e.g.
Laravel's Pint/PHPStan/`composer validate`), and the monorepo/multi-stack
rule in `reference.md` "Stack detection table."

### Phase 2: Automated Checks

Run the detected commands sequentially. Report results in a summary table:

```
| Check              | Status | Details                    |
|--------------------|--------|----------------------------|
| Composer validate  | PASS   |                            |
| Pint (formatting)  | FAIL   | 3 files need formatting    |
| PHPStan            | PASS   | Level 5, 0 errors          |
| Tests              | PASS   | 47 passed, 0 failed        |
```

**If any check fails:**
1. Attempt to fix automatically (e.g., run `vendor/bin/pint` to fix formatting)
2. Re-run the failing check
3. If it still fails, report the failure clearly and continue to Phase 3 —
   the manual test plan should note that automated checks have failures

### Phase 3: Change Analysis

Gather context about what was implemented:

1. **Read the blueprint** — look for plan files in `.plans/`, `plans/`, or `.autopilot/`.
   Extract: objectives, acceptance criteria, step descriptions, and any
   verification commands listed in the plan.

2. **Read the diff** — run `git diff <base-branch>...HEAD` (detect base branch
   from git config or default to `master`/`main`). Identify:
   - New/modified routes (web.php, api.php, or equivalent)
   - New/modified components (Livewire, React, Vue, controllers, etc.)
   - New/modified views/templates
   - Database changes (migrations, seeders, model changes)
   - New/modified config files
   - New/modified CLI commands
   - New/modified tests

3. **Dispatch reviewer agents** — based on which files changed in the diff,
   launch the relevant reviewer agents **in parallel** using the Agent tool.
   Each agent reviews only the changed files in its domain. This step is
   **stack-aware**: detect the changed files' language/framework the same
   way blueprint-review detects a blueprint's stack, then map to the
   matching global reviewer agent — full mapping table, project-local
   reviewer precedence, and dispatch-discipline notes in `reference.md`
   "Reviewer agent dispatch table."

   Only dispatch agents for categories where files actually changed — don't
   run every reviewer on every post-flight.

   **Agent prompt template:**
   ```
   Review the following changed files for [domain] issues.
   This is a post-flight review after autopilot implementation.

   Changed files in your domain:
   [list of file paths]

   Focus on:
   - [domain-specific concerns from agent description]
   - Flag any CRITICAL or HIGH issues
   - Note any risk areas that should be manually tested

   Report findings as a short list: file, line, severity, issue.
   Keep it concise — this feeds into a manual test plan.
   ```

   **Build failure fallback:** If Phase 2 reported a build failure that
   couldn't be auto-fixed, also dispatch `build-error-resolver` with the
   error output before running the other reviewers.

4. **Collect reviewer findings** — merge all agent results into a unified
   risk report. Deduplicate overlapping findings. Categorize by severity:
   - **CRITICAL** — must fix before merging (security, data loss, broken functionality)
   - **HIGH** — should fix before merging (convention violations, potential bugs)
   - **MEDIUM** — worth noting in the test plan (edge cases, performance)

   Reviewer findings feed directly into Phase 4's Risk Areas section.

### Phase 4: Manual Test Plan

Generate a concrete, actionable test plan grouped by feature area, following
`template.md` section 4 (Prerequisites, one block per Feature, CLI Commands
if applicable). Grouping rules and what feeds each block are in
`reference.md` "Grouping test steps."

**Rules for test steps:**
- Every step must be a concrete action, not a vague instruction
- Include the specific URL, button, form field, or command
- State the expected outcome explicitly
- Group by feature, not by file
- Include edge cases from the plan's acceptance criteria / manual test hints
- For UI: describe what the user should see, not implementation details
- For CLI: provide copy-pasteable commands with expected output
- For API: provide curl commands or equivalent

**What NOT to include:**
- Steps that duplicate what automated tests already cover
- Generic advice ("make sure the page loads")
- Implementation details the tester doesn't need to know
- Steps for features that weren't changed

---

## Output Format

Assemble the final chat response following `template.md` end to end: (1)
Automated Check Results, (2) Change Summary, (3) Reviewer Findings grouped
CRITICAL → HIGH → MEDIUM, (4) the Phase 4 Manual Test Plan, (5) Risk Flags
if any exist. Omit a subsection entirely rather than leaving it empty — see
template.md's inline comments for what to drop and when. One full worked
example (Laravel list page, all 5 sections filled) is in `examples/sample.md`.

---

## Bundled resources

- **`template.md`** — the skeleton for the final chat response (Output
  Format's 5 sections, with inline fill-in comments). Post-flight's output
  is conversational, not a saved file — this is the response structure to
  follow at Phase 4 / Output Format time, not something to copy to disk.
- **`examples/sample.md`** — one complete worked report (Laravel list page,
  all 5 sections filled with realistic findings and test steps). Read it if
  a placeholder in template.md is unclear.
- **`reference.md`** — read during Phase 1 (full stack detection table),
  Phase 3 (full reviewer agent dispatch table, base branch detection,
  severity definitions), or when a run hits an edge case (stale plan, no
  base branch resolves, huge diff, no matching reviewer agent, and more —
  see its edge cases table).
- **`scripts/validate.sh`** — structural self-check for a saved report
  (`scripts/validate.sh <path-to-report.md>`): required sections present,
  section 1 is a table, section 3 groups by severity (or states no reviewer
  matched), section 4 has Prerequisites checkboxes and a Feature block, no
  vague outcomes. Optional — only useful if you've written the drafted
  response to a file before presenting it; see reference.md "Saving the report."
