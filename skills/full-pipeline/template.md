<!--
TEMPLATE — Pipeline Run Report

full-pipeline's own output is not a file it writes to disk; it is the shape
of the chat response it prints while orchestrating other skills. Follow this
structure for every invocation (standard or --quick). Replace every
[BRACKETED] placeholder; delete comment lines (like this one) before sending.

If the user asks you to save a record of the run, write the filled-in
version of this structure to a plain text/markdown file — scripts/validate.sh
can check that saved copy for structural completeness.
-->

## Pipeline start banner

<!-- One line, printed before anything else. Variant is "standard" unless
     --quick/quick/fast appeared in the invocation. -->

```
Full pipeline ([standard|quick]): "[OBJECTIVE TEXT AS GIVEN OR OPTIMIZED]"
```

## Input assessment line

<!-- Printed for every tier EXCEPT `ready` (a ready input just proceeds —
     do not print a line saying nothing special happened). The second line
     states the routing consequence. Examples per tier below; print only
     the matching one. -->

```
Input assessment: rough — [MATCHED SIGNAL(S), e.g. "no scope/criteria, ambiguous verb 'improve'"]
Running prompt-optimizer first.
```

```
Input assessment: idea — [MATCHED SIGNAL(S), e.g. "exploratory phrasing, two competing directions"]
Running brainstorming first — pipeline resumes when a direction converges.
```

```
Input assessment: plan — [e.g. "objective names .plans/foo.md" or "pasted text is plan-shaped (numbered steps + criteria)"]
[Skipping Blueprint — using existing plan at [PATH] | Saved pasted plan to [PATH], skipping Blueprint]
```

## TDD verdict block

<!-- Always printed, standard and quick alike, before the plan/blueprint
     step. verdict is one of yes | partial | no. reason is ONE line citing
     the matched signal(s) that decided it, or "manual override: --tdd" /
     "manual override: --no-tdd" if the user forced it. -->

```
── TDD assessment ─────────────────────────────────
  verdict: [yes|partial|no]
  reason:  [one-line matched-signal summary, or manual override note]
  override: pass --tdd or --no-tdd to force
```

## Per-step blocks (repeat for every step in the resolved flow)

<!-- T = total step count for this run (see reference.md's step-count
     matrix). Print this header immediately before invoking each step's
     skill/agent, then the one-line result summary immediately after it
     completes — do not batch all headers up front. -->

```
── Step [N]/[T]: [Step Name] ──────────────────────
[one-line result summary once the step finishes, e.g.
 "Plan created: plans/2026-07-14-crew-budget-summary.md"]
```

<!-- Repeat the block above for each step actually run in this invocation's
     resolved flow. Normal totals: standard 5–8 steps, quick 4–6 steps
     (reference.md §2's matrix). The `plan` tier pushes the floor lower —
     standard 4, quick 3 (reference.md §6). Review & Close is always the
     last counted step. Skip printing a block for a step that was skipped
     by the tier router or the TDD verdict; do not print "skipped"
     placeholders for steps that structurally don't exist in this run. -->

## Change log file (written by Review & Close)

<!-- Written to [PLAN-BASENAME]-changelog.md next to the plan file. The
     "What changed" bullets are also printed in chat as the closing summary.
     Descriptions are plain English about behavior ("swap requests now
     reject overlapping shifts"), never diff mechanics ("added method"). -->

```markdown
# Change log — [OBJECTIVE, one line]

- Date: [yyyy-mm-dd]
- Plan: [PLAN PATH]
- TDD: [yes|partial|no]
- Commits: [START-SHA]..[END-SHA][, or "uncommitted changes included" / "git unreadable — built from autopilot step reports"]

## What changed

### [Blueprint step 1 name]
- `[path/to/file]` — [plain-English description of what happened here and why]
- `[path/to/other/file]` — [...]

### [Blueprint step 2 name]
- ...

## How to verify

[manual test plan carried over from Post-Flight]

## Commits

- [sha] [message]
```

## Terminal block — pick exactly one

### A. Success

```
Pipeline complete. [T]/[T] steps finished.
  Plan:        [path from Blueprint/Light Plan step]
  Tests:       [GREEN test file list, or "n/a — tdd: no"]
  Post-flight: [pass/warn summary, e.g. "build passed, coverage 78% (WARN, floor 80%)"]
  Change log:  [path to the Review & Close change log]
  Manual test plan: [pointer to post-flight's output, also embedded in the change log]
```

### B. Failure

<!-- Mirrors the "On Failure" contract in SKILL.md exactly. Do not soften
     this into prose — keep the four lines below in this order so a human
     scanning fast can find "what to fix" without re-reading the whole
     transcript. -->

```
PIPELINE FAILED at Step [N]: [Step Name]
  Reason: [why the step failed — CRITICAL findings, build error, RED that
           didn't clear, etc.]
  Completed: [comma-separated list of prior step names that finished OK]
  Fix: [what the user needs to do, and which step to re-run from]
```
