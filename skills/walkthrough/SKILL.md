---
name: walkthrough
description: Read a plan together with the user until both sides provably understand it, then harden it into a deterministic runsheet that a fresh agent (or workflow) could execute cold. Takes one plan file OR a multi-file blueprint dir. TRIGGER when the user says "walk me through <plan>", "/walkthrough <path>", "let's read this plan together", "make this plan deterministic", "turn this plan into a runsheet", or opens a session pointing at a plan they want to internalize before building. DO NOT TRIGGER for creating a plan from scratch (use blueprint/light-plan) or for a quick summary of a doc (just read it).
---

# Walkthrough — shared understanding → deterministic runsheet

Two jobs, in order, never skipping the first:

1. **Sync understanding.** The user is reading the same markdown in their editor. Walk it
   section by section until *both* of you understand it the same way — and the plan itself
   gets corrected where it's wrong, stale, or ambiguous.
2. **Determinize.** Convert the agreed plan into a runsheet of execution units concrete
   enough that a fresh agent, an autopilot run, or a Workflow script could execute each
   step cold — or say exactly why a step can't be deterministic yet.

## Phase 0 — Ingest

- **Input**: `$ARGUMENTS` is a file path or a directory.
  - **Single file** → that's the plan.
  - **Directory / blueprint** → find the spine first: `README.md`, `ROADMAP.md`,
    `BRIEF.md`, `index.md`, or numeric ordering (`00-*`, `phase-1-*`). Read the spine,
    then the parts in dependency order. Treat the set as ONE plan with per-file anchors.
  - **No argument** → list candidates from `.plans/`, `.planning/`, `briefs/`, `plan/`,
    `plans/` (including subdirectories, e.g. `plans/<topic>/` from blueprint batch mode),
    `docs/*plan*.md` (newest first, max 6) and ask which one.
- Build a **section map**: for every section, record `file:line` of its heading. Every
  reference you make from here on cites `file:line` so the user can follow in their
  open editor. This is non-negotiable — it is what keeps the two readings in sync.

## Phase 1 — Walkthrough loop

Work in section-sized chunks (or file-sized for blueprints). Per chunk:

1. **Restate, don't recite** (2–4 sentences): what this section commits to, why, and what
   it depends on. Cite `file:line`.
2. **Verify against reality.** Plans rot. Check the claims that are checkable *now*:
   do the named files/functions/flags still exist? Do line references still hold? Does a
   "current state" claim match `git log`/the code? Mark each: ✅ holds / ⚠️ drifted /
   ❌ wrong — with evidence. (Read the codebase; don't take the plan's word for it. See
   reference.md "Verification techniques cheat-sheet" for how to check each claim type.)
3. **Flag the soft spots**: ambiguity ("which of two readings?"), contradiction with an
   earlier section, missing acceptance criterion, hidden decision, undefined term.
4. **Checkpoint with the user** — one AskUserQuestion per chunk at most, batching:
   - genuine decision points the plan left open (give options + your recommendation);
   - comprehension check *both ways*: state the one thing in this chunk most likely to be
     misread and ask if their reading matches — and invite them to challenge yours.
   Don't quiz for quizzing's sake; if a chunk is unambiguous and verified, say so in one
   line and move on.
5. **Keep a divergence ledger** (in-memory table): `file:line · what · resolution
   (decided|corrected|deferred)`. This becomes the walkthrough log.

Pace: for long plans, offer after ~3 chunks to continue chunk-by-chunk or batch the rest
and surface only ⚠️/❌/decision items. Respect their choice.

## Phase 2 — Determinize

After (not during) the walkthrough, convert every actionable item into an **execution
unit**:

```markdown
### S07 — <imperative goal, one line>
- **files**: exact paths (globs only if enumerated at runtime by a stated command)
- **pre**: preconditions (branch, prior steps, env, migrations run)
- **do**: the concrete change or the exact command(s) — no "update as needed"
- **accept**: an observable check — a command + expected output, a test name, a URL +
  what to see. If acceptance can't be stated, the step is not deterministic yet.
- **depends**: [S03, S05]   **parallel-group**: B   **size**: S/M/L
- **agent-ready**: yes | no — <what's missing: decision D2, credentials, manual UI step>
```

(size and parallel-group thresholds, and the `agent-ready: no` reason vocabulary
— decision/physical/auth/tooling/social/policy — are in reference.md.)

Rules:
- A vague step gets exactly one of: resolved (by reading the code or asking one question),
  or demoted to **`BLOCKED(D<n>)`** referencing an entry in an explicit **Decisions
  needed** list. No silently-vague steps survive.
- Manual-by-nature steps (Notion UI toggles, credential creation, physical-world) are
  first-class units marked `agent-ready: no (manual)` — determinism includes knowing what
  *can't* be automated.
- Order the units; mark parallel groups; note the critical path.

**Output artifact**: `<plan-basename>.runsheet.md` next to the plan (blueprint → one
consolidated runsheet in the spine's directory), containing: header (source plan(s) +
date + git rev), the ordered units, the Decisions-needed list, and the walkthrough log
(the divergence ledger, verbatim). Copy `template.md` for the skeleton rather than
freehanding the structure; see `examples/sample-runsheet.md` for a fully assembled
example.

## Phase 3 — Close the loop

1. **Write corrections back** to the original plan for anything the walkthrough proved
   wrong or decided — *offer first, one line, then apply on yes*. Never leave the plan
   contradicting the runsheet.
2. **Resolve the Decisions-needed list with AskUserQuestion.** Don't leave D-items as a
   passive list in the runsheet — put each decidable-now decision to the user directly
   (batch up to 4 per call, more calls if needed). For every question include:
   - a one-to-two-sentence **why**: what this decision blocks and why it can't be
     defaulted (put it in the `question` text);
   - a **recommendation**: your preferred option FIRST, labeled "(Recommended)", with
     the trade-off in its description.
   Only decisions that genuinely cannot be made yet (need usage data, an external event,
   a credential the user must create out-of-band) stay open — mark those `deferred` with
   the concrete trigger that will unblock them ("after 2 weeks of M1 use"), not "later".
   After answers land, update the runsheet: flip resolved `BLOCKED(D<n>)` units to
   agent-ready, record each answer in the Decisions list, and add ledger rows.
3. **Offer next moves** (one line each, only the applicable ones):
   - execute now: `autopilot`/step-by-step this session, or a Workflow script generated
     from the parallel groups (Workflow needs the user's explicit opt-in — offer, don't run);
   - `TaskCreate` the units or just the BLOCKED decisions;
   - note down any non-obvious decision made during the walkthrough (offer, don't
     auto-write).
4. **Exit summary**: ✅ sections verified, ⚠️/❌ corrected, decisions made vs deferred
   (with each deferral's unblock trigger), the runsheet path, and the single next action.

## Style constraints

- `file:line` on every claim about the plan — the user is following along in the file.
- Restate in your own words; quoting the plan back proves nothing about understanding.
- One question per chunk, batched; recommendations always included.
- The runsheet is prose-free by design: units, dependencies, checks. All narrative lives
  in the walkthrough log.
- If the plan is already deterministic (rare), say so, skip Phase 2 rewriting, and emit
  the runsheet as a thin index over the plan's own steps.

## Bundled resources

- **template.md** — the runsheet skeleton with inline fill-in comments. Copy it for
  Phase 2 rather than freehanding the structure.
- **examples/sample-runsheet.md** — one complete worked runsheet (adding rate-limiting
  to an API), showing units, a BLOCKED decision, and a walkthrough log end to end.
- **reference.md** — read when: deciding whether walkthrough is even the right tool for
  what the user's asking, Phase 0 hits a directory with no obvious spine, a verification
  claim is hard to check, a unit won't resolve to `agent-ready: yes`, or you're unsure
  how to label a ledger row (decided/corrected/deferred), a unit's size (S/M/L), or a
  parallel-group.
- **scripts/validate.sh** — run against a finished runsheet
  (`scripts/validate.sh <plan-basename>.runsheet.md`) before Phase 3 to catch missing
  sections, incomplete units, unresolved `BLOCKED` references, or vague `do` fields.
