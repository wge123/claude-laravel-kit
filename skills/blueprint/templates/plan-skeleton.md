<!--
Per-step skeleton for a blueprint plan file. One block per step, in dependency order.
Fill every field — a step a fresh agent can't execute cold is not done. Delete this
comment block before writing the real plan file.
-->

## Step N — <imperative title, one line>

**ID**: S0N
**Depends on**: [S0X, S0Y] (or "none — can start immediately")
**Blocks**: [S0Z] (steps that cannot start until this one is done; "none" if terminal)
**Parallel group**: <letter, e.g. A> (steps in the same group have no shared files or
  output dependencies and can run concurrently; "serial" if it must run alone)
**Model tier**: strongest | default
**Branch/PR**: `feature/<slug>-step-N` → PR against `<base branch>` (or "direct mode —
  edit in place" if git/gh is unavailable)

### Context brief

Everything a fresh agent needs to execute this step without reading any other step or
prior session history:
- **Relevant files**: exact paths this step reads or touches
- **Decisions already made**: constraints or choices settled earlier in the plan that
  this step must respect (cite the step/section that decided them)
- **Constraints**: invariants that must hold before and after (e.g. "existing tests
  pass", "no provider imports in core")
- **Non-goals**: what this step explicitly does not do (prevents scope creep into a
  later step's territory)

### Tasks

- [ ] <concrete, ordered task>
- [ ] <concrete, ordered task>

### Verification

Exact commands to run after the tasks are done, with what "pass" looks like:

```bash
<command>
```

### Exit criteria

- [ ] <observable condition — a test name, a command's expected output, a behavior to
  confirm — not "looks good">

### Rollback

How to undo this step cleanly if it fails partway or needs to be reverted after merge
(e.g. "revert the PR — no migrations, no external side effects" or "run `<down
migration>`, then revert").
