---
name: full-pipeline
description: >-
  Orchestrates the complete idea-to-verified-implementation workflow as a single
  invocation. Routes input by maturity — raw idea runs brainstorming first,
  rough prompt runs prompt-optimizer, well-structured prompt goes straight to
  blueprint, and input that is already a plan skips straight to review — then
  runs adversarial review, executes via autopilot, and verifies with
  post-flight. Supports a --quick variant that uses light-plan instead.
  TRIGGER when: user says "full pipeline", "full-pipeline", "run the pipeline",
  or "/full-pipeline [objective]".
  DO NOT TRIGGER when: user wants a single skill (just blueprint, just post-flight),
  says "just do it" without mentioning pipeline, or wants only to brainstorm
  with no intent to build afterwards.
origin: custom
category: Orchestration & pipelines
---

# Full Pipeline — Idea to Verified Implementation

Turn an objective into a fully implemented, reviewed, and verified feature in a
single invocation. Chains prompt optimization, blueprint planning, adversarial
review, autonomous execution, and post-flight verification.

## When to Use

- You have anything from a half-formed idea to a finished plan and want end-to-end execution
- You want the full quality pipeline: plan, review, implement, verify
- You want a single command that does everything from idea to working code

**Do not use** when:
- You only need one step (use that skill directly instead)
- You want to explore an idea with no intent to build afterwards (use the brainstorming skill alone)
- The task is trivial (just do it directly)

## Bundled Resources

- **template.md** — the structure this skill's own output (the printed run
  report) must follow: start banner, TDD verdict block, per-step headers,
  terminal success/failure block. Follow it for every invocation.
- **reference.md** — full TDD signal lists (§1), the step-count matrix for
  every variant/verdict combo (§2), the `--quick`/`--tdd`/`--no-tdd`
  interaction matrix (§3), per-step failure/recovery instructions (§4), when
  to use full-pipeline vs. an individual skill (§5), and how to handle an
  objective that already names an existing plan file (§6). Read the relevant
  section when a run hits an edge case not spelled out below.
- **examples/sample.md** — one complete worked run report (standard
  pipeline, TDD `partial`, 6 steps, success) showing the exact output shape
  end to end, including the Review & Close change log summary.
- **scripts/validate.sh** — run against a saved copy of a run report (e.g.
  `/full-pipeline ... | tee run.log`) to check it structurally matches
  template.md: TDD block present, step headers sequential with a consistent
  total, exactly one terminal block with its required fields. Not needed for
  normal use — only when a run's output was captured to a file and needs a
  structural sanity check.

## How It Works

### Input Assessment — four-tier router

Before starting, classify the input into ONE of four maturity tiers and route
accordingly. Print the tier and the matched signals as the first line after the
start banner (shape: template.md "Input assessment line").

| Tier | What it looks like | Route |
|---|---|---|
| **idea** | User doesn't yet know *what* to build | Step 0 (Brainstorm) first, then re-assess the converged output |
| **rough** | Knows what they want, badly stated | Step 1 (Prompt Optimize), then Blueprint |
| **ready** | Clear objective, scope, criteria | Skip Steps 0–1, straight to Blueprint |
| **plan** | Input IS already a plan (file or pasted text) | Skip Steps 0–2, straight to Blueprint Review (`reference.md` §6) |

**Tier signals (check top-down, first match wins):**

- **plan** — objective names an existing plan file ("implement `.plans/foo.md`"),
  OR the pasted text is plan-shaped: numbered steps/tasks with per-step detail,
  acceptance criteria, or file paths. A pasted plan gets written verbatim to
  `.plans/<yyyy-mm-dd>-<slug>.md` first so the rest of the pipeline has a file
  to point at.
- **idea** — exploratory language ("maybe", "something like", "not sure",
  "what if", "could we"), open questions, multiple competing directions, or no
  concrete deliverable nameable from the text. The user is deciding *what*,
  not *how*.
- **rough** — a concrete deliverable is nameable, but: fewer than 3 sentences,
  no scope or acceptance criteria, ambiguous verbs ("improve", "fix things",
  "make better").
- **ready** — clear objective, scope hints, acceptance criteria (or close
  enough that an optimizer pass would only rephrase it).

When in doubt between **idea** and **rough**: if you could write a one-line
objective for it right now without guessing the user's intent, it's rough;
otherwise it's an idea.

### TDD Worth-It Assessment

After input assessment but before Blueprint, decide whether TDD adds value for
this objective. Score the objective against the signals below and emit a verdict:
`tdd: yes | partial | no`. Print the verdict and the matched signals before
proceeding so the user can override.

**Manual override (always wins):**
- User wrote `--tdd` anywhere in the invocation -> force `yes`
- User wrote `--no-tdd` anywhere in the invocation -> force `no`

**Signals TDD IS worth it (count these — 2+ matches -> `yes`):** services,
jobs, commands, listeners, observers, policies; Eloquent queries, scopes,
computed attributes, accessors/mutators; validation rules, form requests;
calculations, aggregations, summaries, rollups; parsers, formatters,
exporters/importers; API endpoints, controllers with logic, webhooks; a bug
fix with a reproducible failing scenario; multi-database joins; Livewire
component methods (not just UI state).

**Signals TDD IS NOT worth it (2+ matches -> `no`):** pure CSS/styling/theming;
Blade restructuring with no logic change; Alpine-only UI behavior (toggle,
dropdown, hover); pure-declaration DataTable config tweaks; audit pipeline
runs; docs/README/comment/rename-only changes; scaffolding from a template
with no custom logic; wire:navigate tuning; Bootstrap class swaps.

Full lists, scoring edge cases, and the quick-mode 3+ threshold rationale:
`reference.md` §1.

**Mixed signals -> `partial`:** test the testable slice only (e.g. the service
method behind a new UI), skip the rest. Autopilot is told which steps require
RED->GREEN and which do not.

**Tie / ambiguous -> default to `no`** for this codebase. TDD is opt-in here
because the project is UI-heavy; forcing it on visual work produces brittle
DOM assertions. The user can re-run with `--tdd` if the verdict was wrong.

---

### Standard Pipeline (5–8 steps depending on tier and TDD verdict)

Base flow is Blueprint -> Blueprint Review -> Autopilot -> Post-Flight ->
Review & Close (5 steps). Brainstorm, Prompt Optimize, and Test Authoring are
added by the tier router and TDD verdict; the `plan` tier removes Blueprint.
Full matrix: `reference.md` §2.

#### Step 0: [Conditional] Brainstorm

**Run only if** the tier router said **idea**.
**Invoke:** the `brainstorming` skill on the raw input. This step is
interactive — the pipeline pauses while the user explores the idea, and
resumes when they converge on a direction (they say "go", "build it",
"that one", or equivalent).
**Success:** A concrete direction the user has agreed to. Re-run the tier
router on the converged statement (it usually lands on `rough` or `ready`)
and continue from there.
**Failure:** User decides not to build anything -> **STOP** gracefully. That
is a valid outcome of brainstorming, not a pipeline error.
**Blocks proceeding:** No converged direction.

#### Step 1: [Optional] Prompt Optimize

**Invoke:** `/prompt-optimizer` skill on the raw input.
**Skip if:** Input is already well-structured (see assessment above).
**Success:** Optimized prompt produced with clear objective, scope, and criteria.
**Failure:** N/A — always succeeds. Use the optimized output as input to step 2.
**Blocks proceeding:** Nothing — this step is advisory.

#### Step 2: Blueprint

**Invoke:** `/blueprint` skill with the (optionally refined) objective. Pass the
full text as the argument. If TDD verdict is `yes` or `partial`, append:
> "Acceptance criteria for each step must be expressed as testable assertions
> (input -> expected output, or observable state change). For UI-only steps,
> mark them `tdd: skip` in the step metadata."

If the tier router said **plan** (an existing plan file was named, or pasted
plan-shaped text was saved to `.plans/`), skip this step entirely and jump to
Step 3 on that file — see `reference.md` §6.

**Success:** Plan file created in `plans/`.
**Failure:** Skill reports errors -> **STOP**. Surface the errors to the user.
**Blocks proceeding:** No plan file produced.

#### Step 3: Blueprint Review

**Invoke:** `/blueprint-review` skill on the plan directory/file from step 2.
**Success:** No CRITICAL findings remain (HIGH/MEDIUM are OK and informational).
**Failure:** CRITICAL findings that auto-fix couldn't resolve -> **STOP**. Show
the findings and ask the user how to proceed.
**Blocks proceeding:** Unresolved CRITICAL findings.

#### Step 3.5: [Conditional] Test Authoring (RED gate)

**Run only if** TDD verdict is `yes` or `partial`.
**Invoke:** `/tdd` skill scoped to the testable blueprint steps. Draft Pest
tests from each step's acceptance criteria following ODC test patterns (no
factories, seeded DB, `DB::table()->insertGetId()`, schema-prefixed tables,
`DatabaseTransactions`).
**Success:** New tests committed on the active branch as
`test: add reproducers for <feature>`, and the full new test set runs and
fails RED *for the intended reason* (not a setup error). Verdict and the list
of test files are printed.
**Failure:** Tests pass without any implementation (false RED), or fail for
setup reasons unrelated to the missing implementation -> **STOP**. Surface
the failures and let the user decide.
**Blocks proceeding:** No valid RED state confirmed.

#### Step 4: Autopilot

**Invoke:** Launch the `autopilot` agent. Choose the prompt by TDD verdict:

*If `tdd: no`:*
> "Read the reviewed blueprint at [path from step 2]. Each numbered step is a
> task — execute them in order. Do NOT create your own plan in .autopilot/.
> The blueprint has been adversarially reviewed and is ready to execute as-is.
> Use the blueprint file as your sole plan artifact."

*If `tdd: yes` or `partial`:*
> "Read the reviewed blueprint at [path from step 2] and the failing tests
> committed in step 3.5. Each numbered step is a task — execute them in
> order. For any step NOT marked `tdd: skip`, you must (a) confirm its
> test(s) are currently RED, (b) write the minimal implementation to make
> them GREEN, (c) rerun the same test target to confirm GREEN, (d) make a
> checkpoint commit `fix: <step>` on the active branch before moving on.
> For steps marked `tdd: skip`, implement directly without RED->GREEN.
> Do NOT create your own plan in .autopilot/."

**Success:** Autopilot completes all steps; if TDD, all required tests are GREEN.
**Failure:** Autopilot reports build failure, gets stuck, or cannot turn a
required test GREEN -> **STOP**. Show the error and let the user decide how
to proceed.
**Blocks proceeding:** Build failure, autopilot unable to complete, or any
required test still RED.

#### Step 5: Post-Flight

**Invoke:** `/post-flight` skill. If TDD verdict was `yes` or `partial`, pass
`--coverage` to also report Pest coverage against the 80% floor.
**Success:** Build passes, reviewer findings presented, manual test plan generated.
**Failure:** Build broken -> show errors. Coverage below 80% is reported as a
WARN, not a blocker. Reviewer findings are informational, not blockers.
**Blocks proceeding:** Nothing — Review & Close runs regardless.

#### Step 6: Review & Close

The pipeline's closing act: a change log a human can read without opening a
single diff. To make this possible, **record the starting commit
(`git rev-parse HEAD`) before the first step runs** — the close diffs from
there.

**Invoke:** No sub-skill — done inline:

1. Collect the full change set: `git diff --name-status <start-commit>..HEAD`
   plus any uncommitted changes (`git status --porcelain`).
2. Write a change log next to the plan file, named
   `<plan-basename>-changelog.md` (e.g.
   `plans/2026-07-14-shift-swap-request-changelog.md`), containing:
   - **Header:** objective, date, plan path, TDD verdict, commit range.
   - **What changed:** one bullet per file — `path` + a plain-English
     description of what happened there and why, grouped under the blueprint
     step that caused it. Describe the behavior change ("swap requests now
     reject overlapping shifts"), not the diff mechanics ("added method to
     class").
   - **How to verify:** the manual test plan carried over from Post-Flight.
   - **Commits:** the checkpoint commits made during the run, one line each.
3. Print the change log path and the **What changed** bullets in chat — this
   is the pipeline's closing summary, so it must stand alone: a reader who
   saw nothing else should understand what the codebase now does differently.

**Success:** Change log written and printed.
**Failure:** Advisory only — if git state is unreadable, build the file list
from autopilot's own step reports instead and note the degradation in the
change log header. Never fail the pipeline at this step.
**Blocks proceeding:** Nothing — this is the final step.

---

### Quick Variant

**Trigger:** User includes "quick", "--quick", or "fast" in the invocation.
**Flow:** 4 steps (or 5 with TDD) — skips blueprint + blueprint-review.

The tier router still runs first: `idea` input gets the Step 0 brainstorm,
`rough` input gets a lightweight inline tightening (no separate
prompt-optimizer step in quick mode), and `plan` input skips Light Plan
entirely (`reference.md` §6).

The TDD worth-it assessment still runs. Default for quick mode is `tdd: no`
unless the user passes `--tdd` or the objective scores 3+ TDD signals (higher
bar than standard pipeline, since quick mode targets small well-defined work).
Full flag-combination matrix (including the contradictory `--tdd --no-tdd`
case): `reference.md` §3.

#### Step 1: Light Plan

**Invoke:** `/light-plan` skill with the objective.
**Success:** Plan file created in `.plans/`.
**Failure:** Skill reports errors -> **STOP**.

#### Step 1.5: [Conditional] Test Authoring (RED gate)

**Run only if** TDD verdict is `yes`. Same contract as Step 3.5 in the standard
pipeline.

#### Step 2: Autopilot

**Invoke:** Launch the `autopilot` agent to implement the light plan. If TDD
ran, use the TDD-aware autopilot prompt from Step 4.
**Success:** Autopilot completes all steps.
**Failure:** Build failure or stuck -> **STOP**.

#### Step 3: Post-Flight

**Invoke:** `/post-flight` skill (with `--coverage` if TDD ran).
**Success:** Build passes, test plan generated.

#### Step 4: Review & Close

Same contract as Step 6 in the standard pipeline: diff from the recorded
start commit, write `<plan-basename>-changelog.md` next to the light plan,
print the path and the plain-English **What changed** bullets as the closing
summary. Never fails.

---

### Between Each Step

Print a status line before each step:

```
── Step N/T: [Step Name] ──────────────────────────
```

Where T is the total step count:
- Standard: 5 base (Blueprint, Review, Autopilot, Post-Flight, Review & Close);
  +1 each for Brainstorm, Prompt Optimize, and Test Authoring when they run;
  −1 when the `plan` tier removes Blueprint
- Quick: 4 base (Light Plan, Autopilot, Post-Flight, Review & Close);
  +1 each for Brainstorm and Test Authoring; −1 for the `plan` tier

Full matrix broken out by variant × tier × verdict: `reference.md` §2. Output shape for these headers and the
result-summary line: `template.md`.

After each step completes, print a one-line result summary before proceeding.

### Before Step 2: Print TDD Verdict

Before launching the blueprint (or light-plan), print:

```
── TDD assessment ─────────────────────────────────
  verdict: yes | partial | no
  reason:  <one-line matched-signals summary>
  override: pass --tdd or --no-tdd to force
```

This makes the decision visible so the user can interrupt and re-run with an
override if the verdict was wrong for their task.

### On Failure

If any step fails critically:

1. Print which step failed and why
2. Print what completed successfully so far
3. **STOP** — do not continue to the next step
4. Tell the user what to fix and how to re-run from the failed step

Example failure output:
```
PIPELINE FAILED at Step 3: Blueprint Review
  Reason: 2 CRITICAL findings could not be auto-fixed
  Completed: Step 1 (Prompt Optimize), Step 2 (Blueprint)
  Fix: Address the findings above, then re-run from blueprint-review
```

Never restart from Step 1 after a failure past Step 2 — the plan/tests/code
already produced are still valid. Per-step failure signature and the exact
resume instruction to give the user for each step: `reference.md` §4.

## Trigger Patterns

- User says "full pipeline", "full-pipeline", "run the pipeline"
- User says `/full-pipeline [objective]`
- User says `/full-pipeline --quick [objective]` or `/full-pipeline quick [objective]`

## Do Not Trigger

- User wants a single skill (just blueprint, just post-flight)
- User says "just do it" without mentioning pipeline
- User wants brainstorming (use brainstorming skill instead)
- User asks to run only one phase of the pipeline

## Examples

These illustrate *which flow a given invocation triggers*. For the full
printed output of a run end to end, see `examples/sample.md`.

### Standard invocation

```
/full-pipeline "Add crew scheduling page with calendar view, drag-drop assignment, and conflict detection"
```

Tier: **ready** (clear deliverables, specific scope). Pipeline skips
prompt optimization and runs: Blueprint -> Blueprint Review -> Autopilot ->
Post-Flight -> Review & Close.

### Quick invocation

```
/full-pipeline --quick "Add export button to task list page"
```

Runs the quick variant: Light Plan -> Autopilot -> Post-Flight -> Review & Close.
Faster turnaround for smaller, well-defined tasks.

### Rough input triggering prompt optimization

```
/full-pipeline "make the dashboard better"
```

Tier: **rough** — no scope, no criteria, ambiguous verb. Pipeline runs 6 steps:
Prompt Optimize -> Blueprint -> Blueprint Review -> Autopilot -> Post-Flight ->
Review & Close. The optimizer refines "make the dashboard better" into a
structured objective with specific deliverables before planning begins.

### Idea input triggering a brainstorm first

```
/full-pipeline "not sure how to handle crew members being double-booked — maybe some kind of warning? or should we block it?"
```

Tier: **idea** — exploratory language, competing directions, no committed
deliverable. Pipeline runs the brainstorming skill first (interactive), and
when the user converges ("ok, warn on save but allow an override"), re-routes
the converged statement — here it lands on `ready` and continues:
Brainstorm -> Blueprint -> Blueprint Review -> Autopilot -> Post-Flight ->
Review & Close.

### Input that is already a plan

```
/full-pipeline "here's the plan:
1. Add overlap check to ShiftSwapRequestService (reject if shifts intersect) — tests first
2. Surface the rejection reason in the swap modal
3. Backfill index on shift_swap_requests.employee_id"
```

Tier: **plan** — numbered steps with per-step detail. The pasted text is saved
verbatim to `.plans/`, Prompt Optimize and Blueprint are skipped, and the flow
is: Blueprint Review -> Test Authoring -> Autopilot -> Post-Flight ->
Review & Close. Same routing when the objective names an existing plan file
("implement .plans/foo.md").

### TDD auto-enabled by objective shape

```
/full-pipeline "Add a CrewBudgetSummaryService that aggregates job_task.cost grouped by crew, exposes a paginated query for the budgets page, and validates that totals match the legacy ODC report"
```

Multiple TDD signals match (service, aggregation, query, validation, multi-DB
context). Verdict: `yes`. Pipeline runs 6 steps with Test Authoring inserted
between Blueprint Review and Autopilot.

### TDD auto-disabled by objective shape

```
/full-pipeline "Tighten the navbar dropdown hover behavior so the menu doesn't close when the cursor crosses the gap to the submenu"
```

Pure UI/Alpine behavior. Verdict: `no`. Pipeline runs the standard 5 steps with
no test authoring.

### TDD forced on a UI task

```
/full-pipeline --tdd "Add a confirmation modal before deleting a crew"
```

Default verdict would be `no` (UI-only), but `--tdd` forces `yes`. The Livewire
delete method gets a test even though the modal UX itself doesn't.
