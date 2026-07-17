<!--
Skeleton for the runsheet walkthrough writes in Phase 2 (SKILL.md).

Filename: <plan-basename>.runsheet.md, next to the plan.
  Single-file plan `plans/add-rate-limiting.plan.md` -> `plans/add-rate-limiting.runsheet.md`
  Blueprint/directory plan -> one consolidated runsheet in the spine's directory,
  named after the spine file (`ROADMAP.md` -> `ROADMAP.runsheet.md`).

Fill every placeholder, then delete this comment block and the inline <!-- ... -->
comments below before saving — the output file should contain zero HTML comments.
The runsheet is prose-free by design (SKILL.md Style constraints): units,
dependencies, checks. All narrative belongs in the Walkthrough log, not scattered
into the unit bodies.

See examples/sample-runsheet.md for a fully assembled instance of this shape.
-->

# Runsheet: <plan-basename>

- **Source plan(s)**: `<path/to/plan.md>` <!-- list every file for a blueprint -->
- **Date**: <YYYY-MM-DD>
- **Git rev**: `<short-sha>` (<branch>)

## Units

<!--
One block per execution unit. Number sequentially (S01, S02, ...) in the order
you produced them, not necessarily execution order — depends/parallel-group
express order. Every field is required; there is no optional field here — a
step that can't fill one yet is not agent-ready (mark it so, don't omit the field).
-->

### S01 — <imperative goal, one line>
<!-- Verb-first, single outcome. "Add X", not "X should be added" or "Work on X". -->
- **files**: <exact paths; globs only if enumerated at runtime by a stated command>
- **pre**: <preconditions — branch, prior steps merged, env vars set, migrations run>
- **do**: <the concrete change or exact command(s). No "update as needed" — see
  reference.md "Vague step red flags" if you're tempted to write one>
- **accept**: <an observable check: a command + expected output, a test name, a
  URL + what to see. If you can't state this, the step is not deterministic yet —
  go back and narrow the "do" until you can, or demote to BLOCKED>
- **depends**: [<S-ids, or "none">]   **parallel-group**: <letter, or "serial">   **size**: <S/M/L>
- **agent-ready**: yes | no — <if no: what's missing — a decision ID, credentials,
  a manual UI step. See reference.md "agent-ready: no — reason taxonomy">

<!-- Repeat the S0N block above for every unit. Delete this comment when done. -->

## Decisions needed

<!--
One row per BLOCKED(D<n>) referenced above, plus any decision surfaced during
the walkthrough that wasn't resolved live. Omit the table entirely (not an
empty table) if every unit is agent-ready. Status values: decided | corrected |
deferred | open. "deferred" requires a concrete unblock trigger in the Status
cell, not "later" — see reference.md "Divergence ledger resolution taxonomy".
-->

| ID | Decision | Blocks | Status |
|----|----------|--------|--------|
| D1 | <the decision, framed as a question with the live options> | <S-ids> | <decided: chose X — one-clause why | deferred: unblock trigger> |

## Walkthrough log

<!--
The divergence ledger, verbatim, from Phase 1. Every ⚠️/❌ finding and every
decision made during the sync-understanding pass gets a row, even ones that
didn't produce a Decisions-needed entry. This is the only place narrative
lives in the runsheet — don't duplicate it into unit "do" fields.
-->

| file:line | what | resolution |
|-----------|------|------------|
| `<plan-file>:<line>` | <the ambiguity, contradiction, or drift found> | <decided: ... | corrected: ... | deferred: ...> |
