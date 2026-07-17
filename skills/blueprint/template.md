<!--
Full-plan skeleton — the document blueprint writes to plans/<slug>.md (or
plans/<batch-folder>/<slug>.md in batch mode). This is the document-level shell:
header, mode detection, dependency graph, parallel groups, the step list, the
review record, and the change log.

The individual Step blocks that go in the "## Steps" section use the
per-step structure in templates/plan-skeleton.md — don't redefine that
structure here, just drop N of those blocks in dependency order.

Delete this comment block (and every inline <!-- ... --> comment below)
before writing the real plan file.
-->

# Plan: <objective, restated as an imperative title>

**Slug**: `<slug-used-in-filename>` <!-- e.g. migrate-database-to-postgresql -->
**Created**: <YYYY-MM-DD>
**Status**: Draft | Reviewed | In Progress | Complete | Abandoned
**Mode**: Branch/PR (`git` + `gh` detected) | Direct (edit-in-place, no git/gh)
**Base branch**: `<branch>` <!-- omit line entirely in Direct mode -->

## Objective

<One or two sentences: what "done" looks like, stated so an outsider could
verify it without reading the steps.>

## Pre-flight findings

<Results of the Research phase — only include what actually changes how the
plan is written. Skip anything that doesn't affect a decision below.>

- **Git**: <clean / dirty — list uncommitted files if dirty>
- **GitHub CLI**: <authenticated as <user> / not available>
- **Default branch**: `<branch>`
- **Relevant existing plans/memory**: <paths, or "none found">

## Dependency graph

<Mermaid preferred — see reference.md "Dependency graph & parallel groups"
for the rendering convention and how parallel groups are computed.>

```mermaid
graph LR
  S01 --> S02
  S01 --> S03
  S02 --> S04
  S03 --> S04
```

## Parallel groups

| Group | Steps | Can start after |
|-------|-------|------------------|
| A | S01 | immediately |
| B | S02, S03 | S01 |
| serial | S04 | S02, S03 |

## Steps

<!--
One block per step, in dependency order, using the structure defined in
templates/plan-skeleton.md (ID, Depends on, Blocks, Parallel group, Model
tier, Branch/PR, Context brief, Tasks, Verification, Exit criteria,
Rollback). Do not restate that structure here — copy the skeleton block
per step.
-->

## Review record

<Filled in by the Review phase after the strongest-model adversarial pass.
See reference.md "Review checklist" and "Anti-pattern catalog" for what the
reviewer checks against.>

- **Reviewer model**: <e.g. opus>
- **Findings**: <critical findings and how each was fixed, or "none">
- **Anti-patterns checked**: <pass/fail per category, or link to full notes>

## Change log

<Every mutation after the plan is registered goes here — see reference.md
"Plan mutation protocol" for the split/insert/skip/reorder/abandon rules.
Never silently delete or renumber past history; append.>

| Date | Mutation | Step(s) | Reason |
|------|----------|---------|--------|
| <YYYY-MM-DD> | <split/insert/skip/reorder/abandon> | <IDs> | <one line> |
