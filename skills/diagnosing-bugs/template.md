<!--
TEMPLATE — Bug Diagnosis Report

This is the shape a diagnosis should collapse into once Phase 6 is done —
whether you paste it back to the user, drop it in the PR description, or
both. It mirrors the six phases 1:1, so filling it in IS the discipline:
if a slot is hard to fill, that phase wasn't actually finished.

Fill every slot. If a phase was explicitly skipped (Phase 1 rule: skip
only with justification), replace its section body with:
  _Skipped: <reason>_
Don't delete the heading — an absent heading looks like an oversight,
not a decision.

Delete this comment block before shipping the report.
-->

# Diagnosis: <one-line symptom, in the user's words>

**Status:** <in progress | fixed | needs-user-input | no-repro>

## Symptom

<!-- Verbatim or near-verbatim: what the user reported. Include error text,
     screenshots-as-description, or the exact wrong output. This is the
     thing Phase 2 must confirm the loop reproduces — copy it precisely,
     don't paraphrase away the specifics. -->

## Phase 1 — Feedback loop

**Command:** `<the one command — script path, test invocation, curl>`

**Output when run (paste actual output, not a description):**
```
<paste>
```

Loop shape used: <1–10 from SKILL.md's list, e.g. "3. CLI invocation">

Checklist (all four required before Phase 2):
- [ ] Red-capable — asserts the user's exact symptom, not "didn't crash"
- [ ] Deterministic — same verdict every run (flaky: state the pinned repro rate, e.g. "87% over 50 runs")
- [ ] Fast — seconds, not minutes (state actual wall time: `<Ns>`)
- [ ] Agent-runnable unattended (or: HITL script used, path: `<path>`)

## Phase 2 — Reproduce + minimise

- [ ] Loop's failure matches the user's described symptom (not a nearby lookalike)
- [ ] Reproducible across multiple runs (state count/rate for non-deterministic bugs)
- [ ] Exact symptom captured for later verification

**Minimal repro** (everything remaining is load-bearing — cutting any one item below turns the loop green):

<!-- List the minimal set of inputs/config/steps. For each, the implicit
     claim is "removing this makes the bug go away" — that's what
     "load-bearing" means; don't list things you haven't actually tested
     removing. -->

- <element 1>
- <element 2>

## Phase 3 — Hypotheses

<!-- 3–5, ranked, generated BEFORE any were tested. Each needs a stated,
     falsifiable prediction — "if X then Y" — not a vibe. Mark which one
     the user re-ranked or ruled out, if they weighed in. -->

| # | Hypothesis | Falsifiable prediction | Status |
|---|---|---|---|
| 1 | <most likely cause> | If true, <change Y> → bug disappears / <change Z> → gets worse | <confirmed / ruled out / untested> |
| 2 | | | |
| 3 | | | |

**User checkpoint:** <what the user said when shown this list, or "proceeded without user input — AFK">

## Phase 4 — Instrumentation

<!-- One row per probe. Every probe should trace back to a specific
     hypothesis # from Phase 3 — if a probe doesn't map to one, cut it. -->

| Probe | Tests hypothesis # | Tag | Result |
|---|---|---|---|
| <debugger breakpoint / log location> | | `[DEBUG-xxxx]` | <what it showed> |

**Perf branch only** (delete this subsection for non-perf bugs): baseline measurement before/after, tool used (profiler / `performance.now()` / query plan), and the bisection point found.

## Phase 5 — Fix + regression test

**Root cause:** <the confirmed hypothesis, stated plainly>

**Regression test seam:** `<file:line or test path>` — or, if no correct seam exists:
_No correct seam: <why the available seams are too shallow/wide for the real bug pattern — this is itself a finding, carry it into Phase 6>_

- [ ] Failing test written at the seam, watched fail
- [ ] Fix applied
- [ ] Test watched pass
- [ ] Phase 1 loop re-run against the **original, un-minimised** scenario — result: `<pass/fail>`

**Fix summary:** <what changed, one or two sentences — this becomes the commit/PR message body>

## Phase 6 — Cleanup + post-mortem

- [ ] Original repro no longer reproduces
- [ ] Regression test passes (or seam absence documented above)
- [ ] All `[DEBUG-...]` instrumentation removed (`grep` the prefix — paste the empty-result command)
- [ ] Throwaway prototypes deleted or moved to a marked debug location
- [ ] Correct hypothesis stated in the commit/PR message

**What would have prevented this bug?** <architectural gap, missing test seam, tangled coupling — proposed only now, after the fix, with specifics. "Nothing systemic — one-off" is a valid answer.>
