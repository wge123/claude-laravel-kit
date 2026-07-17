# TDD Cycle Log: <!-- feature or bug name, e.g. "Redis-unavailable search fallback" -->

<!--
This is the artifact the tdd-workflow skill actually produces: a running record of
one RED -> GREEN -> REFACTOR cycle, with the evidence the workflow requires at each
gate. Fill it in as you move through SKILL.md Steps 1-7, not after the fact — the
RED/GREEN sections exist to prove the gate was really observed, not summarized from
memory. One log per feature/bug; for a multi-cycle piece of work, stack multiple
"## Cycle N" copies of the RED/Implementation/GREEN/Refactor block under one Journey.
-->

## User Journey
<!-- Step 1. One "As a / I want / so that" sentence. If there are multiple journeys
     for this piece of work, list them all here before picking which one this log covers. -->
As a [role], I want to [action], so that [benefit].

## Test Cases
<!-- Step 2. The full list of cases for this journey, not just the one you're about to
     write. Mark which one this cycle's RED/GREEN evidence below corresponds to. -->
- [ ] <!-- happy path -->
- [ ] <!-- edge case: empty/null/boundary -->
- [ ] <!-- error path: dependency failure, invalid input -->
- [ ] <!-- fallback/degraded-mode behavior, if applicable -->

## RED Evidence
<!-- Step 3. Mandatory gate. Do not fill in "Implementation" below until this section
     is real. Paste the actual failing output, not a description of it. -->
**Test target:** <!-- e.g. `npm test -- Button.test.tsx` or the specific spec file -->
**RED type:** <!-- Runtime RED (compiled + executed + failed) | Compile-time RED (new test exercises the buggy path and fails to compile) -->
```
<!-- paste the failing test run output here -->
```
**Why this is the intended failure** (not a syntax error / broken setup / unrelated regression):
<!-- one sentence -->

**Checkpoint commit (if repo is under Git):** `test: add reproducer for <feature or bug>`
<!-- commit hash, or "N/A — not a git repo" -->

## Implementation
<!-- Step 4. Minimal code to make the RED test pass. Link the diff/file, don't paste
     the whole file unless it's short. -->
<!-- files touched: -->

## GREEN Evidence
<!-- Step 5. Mandatory gate. Rerun the SAME test target from RED Evidence above. -->
**Test target:** <!-- same target as RED Evidence -->
```
<!-- paste the passing test run output here -->
```

**Checkpoint commit (if repo is under Git):** `fix: <feature or bug>`
<!-- commit hash -->

## Refactor
<!-- Step 6. Optional but common. What changed, and confirmation tests stayed green. -->
- <!-- duplication removed / naming improved / etc. -->

**Checkpoint commit (if repo is under Git):** `refactor: clean up after <feature or bug> implementation`
<!-- commit hash, or "skipped — no refactor needed" -->

## Coverage
<!-- Step 7. -->
**Command:** <!-- e.g. `npm run test:coverage` -->
**Result:** <!-- lines / branches / functions / statements, each vs the 80% threshold -->

## Outstanding Test Cases
<!-- Any boxes left unchecked above that are being deferred, and why. Empty is fine
     — it means this cycle covered everything it claimed to. -->
