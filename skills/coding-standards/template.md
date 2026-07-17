<!--
TEMPLATE — Code Quality Review
Fill-in skeleton for the primary output of the coding-standards skill: a
review report applying the principles in SKILL.md to a specific diff, file,
or module. Delete this comment block before sharing.

How to use:
1. Copy this file (or paste its structure into a PR comment / chat reply).
2. Fill every section — comments tell you what belongs there and point back
   to the relevant SKILL.md / reference.md section when a call needs the
   fuller rules.
3. Run scripts/validate.sh against the filled-in file to catch missing
   sections and malformed tables before you show it to anyone.
4. See examples/sample.md for a filled-in reference.
-->

# Code Quality Review: <Module / PR / File(s)>

## Scope

<!-- What was reviewed and against what standard. Keep to 3-4 lines. -->

- Files reviewed:
- Commit / PR / branch:
- Reviewer:
- Date:

## Summary

<!-- One or two sentences: overall quality verdict and the single biggest theme (e.g. "solid structure, but error handling is inconsistent"). -->

## Findings

<!--
One row per issue. Severity bands:
  Critical — bugs, data loss, unhandled errors on a hot path, security-relevant mutation
  Moderate — violates a named principle (DRY/YAGNI/naming/immutability/etc.) with real
             maintainability cost, but not breaking anything today
  Minor    — style/nit, would mention in passing, not worth blocking on
Cite the specific principle from SKILL.md or the smell from reference.md's
Extended Code Smell Catalog — "bad code" isn't a fix-able finding, "violates
DRY, duplicated in 3 files" is.
If a band has zero findings, write "None." under its table instead of an
empty table.
-->

### Critical

| File:Line | Principle / Smell | Issue | Suggested Fix |
|---|---|---|---|
| | | | |

### Moderate

| File:Line | Principle / Smell | Issue | Suggested Fix |
|---|---|---|---|
| | | | |

### Minor / Nit

| File:Line | Principle / Smell | Issue | Suggested Fix |
|---|---|---|---|
| | | | |

## Code Smells Observed

<!-- Check any that apply. Full catalog + fixes: reference.md > Extended Code Smell Catalog. Only check a box if it's also cited in a Findings row above. -->

- [ ] Long function (>50 lines)
- [ ] Deep nesting (4+ levels)
- [ ] Magic numbers
- [ ] Duplicate code (past the rule of three)
- [ ] Feature envy
- [ ] Primitive obsession
- [ ] God object
- [ ] Shotgun surgery
- [ ] Speculative generality
- [ ] Long parameter list
- [ ] Stringly-typed code
- [ ] Shared mutable state

## Positive Notes

<!-- What's done well. Keep reviews balanced — reinforce the patterns you want to see more of, not just the ones you want fixed. -->

## Recommendation

<!-- Exactly one of: Approve / Approve with comments / Request changes / Blocked. One-line justification. -->

## Checklist

<!-- Copy from SKILL.md's principles, check off what was verified during this review. -->

- [ ] Naming is descriptive (variables, functions, booleans read as predicates)
- [ ] No direct mutation (spread/copy used instead of push/assign-in-place)
- [ ] Errors handled explicitly — not swallowed, not logged-and-rethrown redundantly
- [ ] No unexplained `any` (see reference.md > Type Safety escape hatches)
- [ ] Functions are single-purpose and reasonably sized
- [ ] No magic numbers (named constants used)
- [ ] Comments explain WHY, not WHAT
- [ ] Tests follow AAA pattern with descriptive, outcome-based names
