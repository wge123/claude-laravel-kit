# Blueprint — Reference

Deeper material for the Design and Review phases. SKILL.md stays the lean
workflow description; read this file when you need the actual decision
rules behind "assign model tier", "detect parallel steps", "review against
the anti-pattern catalog", or "mutate a registered plan".

## Model tier assignment

Assign per-step, not per-plan — a single plan usually mixes both.

| Use **strongest** | Use **default** |
|---|---|
| Interface/schema/API design a later step must conform to | Mechanical implementation against an interface already decided |
| Architecture or migration-strategy decisions | Repetitive scaffolding (e.g. "add the same field to 5 models") |
| Ambiguous requirements — the step itself has to make a judgment call | Test writing against a spec the step doesn't have to invent |
| Security-sensitive steps (auth, secrets, payment surfaces) | Config/dependency bumps with a known-good target version |
| The first step in a plan (it sets conventions everything else inherits) | Cleanup/removal steps once the replacement is proven |
| Cross-cutting refactors touching many files with subtle invariants | Docs updates describing what a prior step already built |

If unsure, round up to strongest for the step that decides something and
default for the step that executes a decision already made.

## Dependency graph & parallel groups

- Render as Mermaid (`graph LR`) in the plan header — GitHub, Obsidian, and
  most Markdown viewers render it inline; ASCII art doesn't.
- Two steps belong in the **same parallel group** only if both hold:
  1. No shared file paths between their Context briefs' "Relevant files".
  2. Neither step's output is an input to the other's Tasks or Verification.
- Group letters are assigned in wave order (A = no unmet dependencies, B =
  depends only on group A, ...). A step with any unmet dependency is never
  in group A.
- A step that's the sole member of its wave is still a group of one — don't
  collapse it into "serial" unless nothing else could ever run alongside it
  even after re-ordering.
- Re-check groups after every mutation (see below) — inserting or splitting
  a step can add a shared-file conflict that silently breaks a claimed
  parallel group.

## Anti-pattern catalog (what Review checks)

The adversarial reviewer runs each step (and the plan as a whole) against
these. Treat any hit as a finding to fix before Register, not a note to
leave for later.

| Anti-pattern | Why it breaks cold-start execution |
|---|---|
| **Step too large** (spans what would obviously be 2+ PRs) | A fresh agent burns its context mid-step instead of finishing it |
| **Context brief references another step** ("see Step 2 for the schema") | Defeats the self-contained-brief guarantee — the whole point of the format |
| **Circular dependency** (S03 depends on S05 which depends on S03) | No valid execution order exists |
| **False parallel claim** (two "parallel" steps touch the same file) | Concurrent agents produce a merge conflict or silently clobber each other |
| **Vague exit criteria** ("looks good", "works correctly", "is done") | Not observable — a fresh agent (or reviewer) can't verify pass/fail |
| **Missing rollback** on a step with real side effects (migration, external API call, data write) | No recovery path if the step fails partway or needs reverting post-merge |
| **Wrong model tier** (default on a step that has to make a design judgment call) | Under-specified output that later steps then build on top of |
| **Silent external dependency** (step assumes a human will flip a flag, approve a PR, or configure a secret, without saying so) | Blocks unattended execution with no visible signal why |
| **Untestable verification** (command requires state that doesn't exist yet, or isn't actually runnable — "manually check the UI looks right") | Can't confirm the step worked before moving on |
| **Non-goals missing on a step adjacent to scope creep risk** | Step quietly absorbs work that belongs to a later step, breaking that step's assumptions |

## Review checklist

Beyond the anti-pattern table, the reviewer confirms:

- [ ] Every step's Depends-on/Blocks edges are mutually consistent (if S02
      lists "Depends on: S01", S01 lists "Blocks: S02").
- [ ] The dependency graph has no cycles and matches the step list.
- [ ] Every step's Verification command is copy-pasteable and doesn't assume
      unstated prior state.
- [ ] Branch names are unique across steps and follow the plan's slug
      convention.
- [ ] In batch mode: every output file landed in the correct subfolder, and
      no two input files produced colliding output filenames.
- [ ] Plan-level Objective is verifiable independent of reading every step.

## Plan mutation protocol

Once a plan is registered (Status: Reviewed or later), don't silently edit
step content — every change is one of five typed mutations, each logged in
the Change Log table at the bottom of the plan file.

| Mutation | When | How |
|---|---|---|
| **Split** | A step turns out too large mid-execution | New IDs `S0Na`/`S0Nb` (keep the parent number visible); copy the original's Depends-on to the first half, Blocks to the second half; update any step that referenced the original ID |
| **Insert** | New work discovered that existing steps don't cover | New step gets the next unused ID (don't renumber existing steps); wire its Depends-on/Blocks into the graph; re-check parallel groups |
| **Skip** | A step becomes unnecessary (e.g. upstream change made it moot) | Mark the step header `SKIPPED — <reason>`, keep the block (don't delete), and re-validate every step that had it in Depends-on |
| **Reorder** | Execution order needs to change but the dependency graph still permits it | Only valid if it doesn't violate any existing edge — if it would, that's actually a dependency-graph bug, fix the edges instead |
| **Abandon** | The whole plan (or a step with no viable path forward) is dropped | Mark Status (or the step header) `ABANDONED — <reason>`; never delete the file/block — the audit trail is the point |

Every mutation gets one row in the Change Log: date, mutation type,
affected step ID(s), one-line reason. This is what lets a session that
picks the plan back up understand why the current state doesn't match the
original Design.

## Pre-flight checks (Research phase)

Run before Design, not after — the results change how steps are written:

1. `git status --porcelain` — dirty tree? Note it; don't plan a step that
   assumes a clean starting point without flagging the conflict.
2. `gh auth status` — authenticated? If not, or `gh` isn't installed, switch
   the whole plan to Direct mode (no Branch/PR fields, no CI steps).
3. `git remote -v` / `gh repo view --json defaultBranchRef` — confirms the
   base branch steps should target.
4. Glob for existing plans (`plans/*.md`) and memory files — an objective
   that overlaps a prior plan should extend it, not duplicate it.

## Batch mode edge cases

- **Files that reference each other** (e.g. `group-buttons.md` says "see
  also group-forms.md for the shared input styles") — don't batch these as
  independent agents; either blueprint them as one plan, or note the
  cross-reference explicitly in each agent's prompt so the resulting plans'
  Context briefs stay accurate.
- **Partial batch failure** — if an agent fails on one file, don't block the
  others; report the failure in the batch Summary and let the user decide
  whether to retry that one file solo.
- **Filename collisions** — two source files that would slugify to the same
  output name (`Group: Buttons.md` and `group-buttons.md` → both
  `button-styles.md`) — disambiguate before dispatch, not after.
