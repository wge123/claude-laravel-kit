# full-pipeline — Reference

Deeper material that would otherwise bloat SKILL.md. Read this when you need
the full TDD signal list, the exact step-count/flag matrix, or how to recover
from a mid-pipeline failure. SKILL.md has the condensed version of the TDD
signals — this file is the authoritative full list.

## 1. TDD signal lists (full)

### Signals TDD IS worth it (2+ matches -> `yes`)

- Mentions services, jobs, commands, listeners, observers, policies
- Mentions Eloquent queries, scopes, computed attributes, accessors/mutators
- Mentions validation rules, form requests, custom rules
- Mentions calculations, aggregations, summaries, totals, rollups
- Mentions parsers, formatters, exporters, importers, transformers
- Mentions API endpoints, controllers with logic, webhooks
- Bug fix with a reproducible failing scenario ("when X happens, Y breaks")
- Mentions ValueService, multi-database joins, cross-connection logic
- Mentions Livewire component methods (not just UI state)

### Signals TDD IS NOT worth it (2+ matches -> `no`)

- Pure CSS / styling / theming / spacing / color changes
- Blade template restructuring with no logic change
- Alpine-only UI behavior (toggle, dropdown, modal show/hide, hover)
- DataTable config tweaks that are pure declaration (add a column, reorder)
- Audit pipeline runs (css, bootstrap, filter-audit)
- Documentation, README, comment, or rename-only changes
- Scaffolding a new page from a template with no custom logic
- wire:navigate / SPA navigation behavior tuning
- Bootstrap class swaps or utility-class refactors

### Scoring edge cases

- **1 match on each side** (one "yes" signal, one "no" signal): treat as
  `partial` — the testable slice is whatever matched the "yes" signal;
  everything else follows the "no" side untested.
- **3+ "yes" signals in quick mode**: quick mode's default is `no`, but the
  SKILL.md quick-variant rule bumps the bar to 3+ (vs 2+ in standard) before
  auto-enabling. This is intentional — quick mode targets small, well-defined
  work, so a 2-signal match is more likely incidental phrasing than a real
  need.
- **Objective references an existing service/class by name with no verb
  describing new logic** ("touch up CrewBudgetSummaryService's docblock"):
  do not count the class-name mention alone as a signal — score the verb,
  not the noun.

## 2. Step-count matrix

Review & Close always runs and is always the last counted step, in every
variant and tier — it is included in every T below.

| Variant | Tier | TDD verdict | Steps run | Total (T) |
|---|---|---|---|---|
| Standard | `ready` | `no` | Blueprint -> Blueprint Review -> Autopilot -> Post-Flight -> Review & Close | 5 |
| Standard | `ready` | `yes` / `partial` | + Test Authoring after Blueprint Review | 6 |
| Standard | `rough` | any | + Prompt Optimize before Blueprint | 6 (7 with TDD) |
| Standard | `idea` | any | + Brainstorm first; then whatever the converged tier adds | 6–8 |
| Standard | `plan` | `no` | Blueprint Review -> Autopilot -> Post-Flight -> Review & Close | 4 |
| Standard | `plan` | `yes` / `partial` | + Test Authoring | 5 |
| Quick | `ready`/`rough` | `no` | Light Plan -> Autopilot -> Post-Flight -> Review & Close | 4 |
| Quick | `ready`/`rough` | `yes` | + Test Authoring after Light Plan | 5 |
| Quick | `idea` | any | + Brainstorm first | 5 (6 with TDD) |
| Quick | `plan` | `no` / `yes` | Autopilot -> Post-Flight -> Review & Close (+ Test Authoring) | 3 / 4 |

Brainstorm and Prompt Optimize only exist in the flow when the tier router
flagged them — they are never counted in T when skipped, and no step-header
block is printed for them in that case (see template.md). Quick mode never
runs a separate Prompt Optimize step: `rough` input gets tightened inline
during Light Plan.

## 3. Flag interaction matrix

| Flags present | Effect |
|---|---|
| none | Standard pipeline, TDD verdict auto-scored (2+ threshold) |
| `--quick` / `quick` / `fast` | Quick pipeline, TDD verdict auto-scored (3+ threshold), skips Blueprint + Blueprint Review |
| `--tdd` | Forces verdict `yes` regardless of variant or scored signals |
| `--no-tdd` | Forces verdict `no` regardless of variant or scored signals |
| `--quick --tdd` | Quick flow + forced `yes` -> 4 steps (Light Plan -> Test Authoring -> Autopilot -> Post-Flight) |
| `--tdd --no-tdd` (contradictory) | Treat as user error — ask which one they meant before proceeding. Do not silently pick one. |

`--tdd`/`--no-tdd` always win over the scored verdict, in both variants. They
never change which variant (standard vs quick) runs — variant selection and
TDD verdict are independent axes.

## 4. Failure modes and recovery, per step

| Step | What "failure" looks like | Resume instruction to give the user |
|---|---|---|
| 0. Brainstorm | User decides not to build anything | Not a failure — stop gracefully; nothing has been produced or changed. Re-run `/full-pipeline` whenever a direction firms up |
| 1. Prompt Optimize | Never fails (advisory only) | n/a |
| 2. Blueprint | Skill reports errors building the plan | Fix the underlying ambiguity in the objective, re-run `/full-pipeline` from scratch (cheap — no code changed yet) |
| 3. Blueprint Review | Unresolved CRITICAL findings after auto-fix | Address the findings manually, then re-invoke `/blueprint-review` directly on the plan file, then resume at Step 4 |
| 3.5 Test Authoring | False RED (tests pass with no implementation) or RED for a setup reason unrelated to the missing code | Fix the test setup or the test's own logic, re-run `/tdd` directly on the same plan, then resume at Step 4 |
| 4. Autopilot | Build failure, agent stuck, or a required test won't turn GREEN | Read autopilot's own failure report, fix the blocking issue by hand or with a scoped follow-up prompt, then re-launch autopilot on the same blueprint (do not restart the whole pipeline — the plan and tests are still valid) |
| 5. Post-Flight | Build broken at the verification stage (rare — autopilot should have caught this) | Treat as a Step 4 regression; go back and fix in the codebase, then re-run `/post-flight` alone rather than the whole pipeline |
| 6. Review & Close | Never fails — if git state is unreadable, the change log is built from autopilot's step reports and the degradation is noted in its header | n/a |

General rule: never restart from Step 1 after a failure later than Step 2 —
the plan/tests/code already produced are still valid inputs to a targeted
re-run of just the failed step's own skill.

## 5. When to use full-pipeline vs. the individual skills

| Situation | Use |
|---|---|
| You want everything from idea to verified code in one shot | full-pipeline |
| You already have a reviewed blueprint and just want it built | `autopilot` directly |
| You only want a sanity check on an existing plan | `/blueprint-review` directly |
| You only want to know what to manually test after a change | `/post-flight` directly |
| The ask is one sentence and trivial ("add a console.log here") | Just do it — no skill |
| You want to explore an idea AND build the outcome | full-pipeline — the tier router runs `brainstorming` first, then continues into the build |
| You want to explore an idea with no build intent | `brainstorming` alone, not full-pipeline |

## 6. Input is already a plan (the `plan` tier)

Two triggers, same routing:

- **Named file:** the objective is literally "implement `.plans/foo.md`" or
  similar — a plan file already exists and is named explicitly.
- **Pasted plan text:** the objective's own text is plan-shaped (numbered
  steps/tasks with per-step detail, acceptance criteria, or file paths). Save
  it verbatim to `.plans/<yyyy-mm-dd>-<slug>.md` first — do not rewrite,
  reorder, or "improve" it; blueprint-review is the stage that gets to
  criticize it. From then on treat it exactly like a named file.

**Standard pipeline:** do not run Steps 0–2 — skip straight to Blueprint
Review on the plan file, and renumber the printed step headers accordingly.
Remaining flow is Blueprint Review -> [Test Authoring] -> Autopilot ->
Post-Flight -> Review & Close, giving **T = 4** (`tdd: no`) or **T = 5**
(`tdd: yes`/`partial`) — the standard floor. Say so in the start banner:
`"skipping Blueprint — using existing plan at [path]"` (or
`"saved pasted plan to [path], skipping Blueprint"`).

**Quick variant:** quick has no Blueprint/Blueprint-Review pair to skip — it
only has Step 1 (Light Plan). Skip that step and jump straight to Autopilot
on the plan file. Remaining flow is Autopilot -> Post-Flight -> Review &
Close, giving **T = 3** (`tdd: no`) or **T = 4** (`tdd: yes`) — the quick
floor. Same start-banner note.

Both cases still print the TDD verdict block before the first remaining
step — input already being a plan doesn't exempt the objective from TDD
scoring, only from (re-)planning. Review & Close also still needs the start
commit recorded before the first remaining step runs.
