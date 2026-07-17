# audit-review — reference

Deeper material that doesn't belong in SKILL.md's step-by-step flow. Read this
when a review agent hits an edge case, or before writing the verdict.

## Verdict decision table

SKILL.md's report format has three checkboxes. Pick exactly one:

| Condition | Verdict |
|---|---|
| All four sections (redundancies, consistency, regressions, visual) came back clean | **Ready to commit** |
| Only SUGGESTION-grade findings, or a single isolated finding with an obvious one-line fix, and zero confirmed regressions | **Minor issues** |
| Any CONFIRMED regression (Agent 3), regardless of count | **Needs attention** |
| 2+ findings that touch shared/systemic code (a token file, a base component, a shared util) | **Needs attention** |
| Agent 4 found a visual difference that isn't explainable by the intended change | **Needs attention** |
| Findings conflict with each other (Agent 1 says consolidate X into file A, Agent 2's consistency read implies file B is now canonical) | **Needs attention** — flag the conflict itself as a finding under Consistency Issues before picking a verdict |

Rule of thumb: verdict severity is set by the worst single finding, not an
average. One confirmed regression outweighs ten clean sections.

## Confirmed vs. hypothetical (Agent 3 discipline)

Agent 3 (Regression Check) is the one most tempted to speculate — "removing
this class *might* break something downstream." The skill's rule is
CONFIRMED issues only. Concretely:

- **Confirmed**: you grepped for the old name/selector/export across the
  repo and found (or ruled out) every reference. The finding cites the grep
  command and its output.
- **Not confirmed → don't report**: "this pattern is often used for X so it
  could matter" without having actually searched. If time didn't permit a
  full grep, say so in the report as a caveat under the section, not as a
  finding with fabricated confidence.
- Dynamic references (string-built class names, reflection, config-driven
  lookups) can't be grep-confirmed with certainty — note them explicitly as
  "unverifiable via static search" rather than omitting or overclaiming.

## Common redundancy patterns (Agent 1)

- **Same fix, multiple files**: two agents in audit-implement independently
  fixed the same underlying issue (e.g. both hardcoded a color instead of
  referencing a token) because their group boundaries split files that
  should have been reviewed together.
- **Contradictory definitions**: file A now defines `--spacing-sm: 8px` and
  file B defines `--spacing-sm: 4px` — both "fixed" toward different values.
- **Orphaned rename**: a class/function was renamed in its definition file
  but call sites in a different group's files still use the old name (this
  overlaps with Agent 3's territory — if it breaks something, it's also a
  regression; if it's just dead/duplicate naming, it's a redundancy).
- **Over-fixing**: an agent fixed things outside its report's findings
  because "while I was in there." Flag it even if the extra fix is correct —
  audit-implement's contract is fixes-from-the-report-only, and undocumented
  scope creep is itself a process issue worth surfacing.

## Common consistency patterns (Agent 2)

- **Partial systemic fix**: the audit-implement report flagged an issue as
  systemic (3+ files) but the implementing agent only touched 2 of the 3 —
  check the original group report's file list against the diff.
- **Style drift**: the fix uses a different quoting/spacing/naming
  convention than the surrounding code (e.g. single vs double quotes,
  `camelCase` vs `snake_case` for a new variable).
- **Half-migrated pattern**: old and new patterns now coexist where the fix
  should have been all-or-nothing (e.g. some callers updated to the new API
  signature, others left calling the old one that still happens to work).

## Handling a large diff

When `git diff --stat` shows a large changeset (rule of thumb: 15+ files or
500+ lines), don't paste the full `git diff` into every agent's prompt —
context gets diluted and agents miss things. Instead:

1. Pass each agent the `--stat` summary plus the specific hunks relevant to
   its lens (Agent 1/2 still need full hunks since redundancy/consistency
   requires cross-file comparison; Agent 3 can often work off just the
   removed/changed lines via `git diff -U0`).
2. If the original audit had groups (from audit-global), consider running
   Agent 1/2 per group-pair that share files or concepts, rather than one
   pass over everything — but keep it to the 4-agent structure; don't spawn
   N agents per group, that's audit-implement's job, not this skill's.

## playwright-cli unavailable or no before-screenshots

Agent 4 is conditional. Two distinct skip reasons, and the report must say
which:

- **No playwright-cli available**: `Skipped — no playwright-cli`
- **playwright-cli available but no before-screenshots exist** (audit-
  implement wasn't given a dev URL, or the audit predates screenshot
  capture): `Skipped — no before-screenshots found`

Don't silently drop the Visual Comparison section in either case — a missing
section reads as "not checked" whereas an explicit skip reason reads as
"checked, correctly not applicable."

## Empty or trivial diff

If `git diff --stat` shows nothing (audit-implement made no changes, e.g.
because every finding was SUGGESTION-level and skipped), don't spawn the
four review agents — there's nothing to review. Report:

```
## Post-Implementation Review

No changes detected (`git diff` is empty). audit-implement made no fixes —
check code-review/reviews/{type}-audit/group-*.md to confirm findings were
genuinely absent or all SUGGESTION-level and skipped by design.
```

## Where the report lives

Save the filled template to:

```
code-review/reviews/{type}-audit/post-implementation-review.md
```

This matches the sibling skills' convention (`code-review/reviews/{type}-
audit/group-*.md` from audit-implement, `screenshots/` from both) — keeping
every artifact for one audit run under the same directory makes the whole
pipeline's output discoverable from one path.
