---
name: audit-review
description: "Reviews implemented audit fixes for redundancies, conflicts, and correctness. Runs after audit-implement to catch cross-group issues that parallel agents couldn't see."
argument-hint: "[type] — e.g. 'css', 'bootstrap'"
user-only: true
allowed-tools: Agent, Bash, Read, Grep, Glob, Bash(playwright-cli:*)
---

<objective>
After audit-implement runs parallel agents (one per group), review the combined result holistically. Each agent only saw its own group — this skill sees the full picture and catches:

- Redundant/duplicate fixes across groups
- Conflicting changes (two agents changed the same file differently)
- Regressions (a fix in one file broke something in another)
- Missed opportunities (patterns that should be consistent but aren't)

This is a READ-ONLY review. It reports issues — it does not make changes.
</objective>

<bundled_resources>
- `template.md` — the exact skeleton for the report in step_3_report, with a
  comment on how to fill each section. Fill this, don't freehand the report.
- `reference.md` — verdict decision table, confirmed-vs-hypothetical
  discipline for Agent 3, common redundancy/consistency patterns, and edge
  cases (large diff, empty diff, no screenshots). Read when an agent's
  finding doesn't map cleanly onto the report format, or before picking a
  verdict.
- `examples/sample.md` — one filled, realistic report (a CSS audit) to
  calibrate tone and specificity against.
- `scripts/validate.sh <path>` — run against the saved report before
  presenting it; checks required sections, no leftover placeholders, and
  exactly one Verdict box checked.
</bundled_resources>

<steps>

<step_1_gather_changes>
Get the full picture of what was changed:

```bash
git diff --stat
git diff
```
</step_1_gather_changes>

<step_2_parallel_reviews>
Spawn these review agents in parallel — each looks at the same diff from a different angle:

### Agent 1: Redundancy Check
> Read the full `git diff` output. Look for:
> - Duplicate changes: the same fix applied in multiple files when it should be in one place
> - Contradictory changes: two files now define the same thing differently
> - Orphaned references: a class/variable was renamed in one file but references in other files weren't updated
> - Over-fixing: changes that go beyond what was asked
>
> Report each issue with file paths and what should be done.

### Agent 2: Consistency Check
> Read the full `git diff` output and the relevant source files. Look for:
> - Inconsistent patterns: one file was fixed but a similar value in another file wasn't
> - Partial fixes: a systemic issue was only fixed in some files
> - Style drift: the fixes introduced a different coding style than the surrounding code
> - Missing related changes: if a class was removed, check that nothing still references it
>
> Report each issue with file paths and what should be done.

### Agent 3: Regression Check
> Read the full `git diff` output. Look for:
> - Removed code that might still be needed
> - Changed selectors/names that could break things elsewhere
> - Focus state or accessibility changes with unintended side effects
>
> For each concern, grep the codebase to verify whether the removed/changed thing is referenced elsewhere.
> Report confirmed issues only — don't report hypotheticals.

### Agent 4: Screenshot Comparison (if playwright-cli available)
> Capture the same pages as any existing before-screenshots.
> Compare visually — any layout shifts, missing elements, or broken styling?
> Store after-screenshots in: `code-review/reviews/{type}-audit/screenshots/after-implement/`
> Report any visual differences.

Launch all 4 agents in parallel.
</step_2_parallel_reviews>

<step_3_report>
Collect all agent findings, fill `~/.claude/skills/audit-review/template.md`, and:

1. Save the filled report to `code-review/reviews/{type}-audit/post-implementation-review.md`
2. Run `~/.claude/skills/audit-review/scripts/validate.sh` against it and fix any reported gaps
3. Present the same content to the user in chat

See `template.md` for the exact section-by-section fill instructions and `reference.md`
for the verdict decision table and edge cases (large diff, empty diff, no screenshots).
</step_3_report>

</steps>

<rules>
- This is READ-ONLY on the audited codebase — do not make any code changes. Writing the report itself to `code-review/reviews/{type}-audit/post-implementation-review.md` is not a code change and is expected.
- Launch all review agents in PARALLEL
- Each agent should grep/read to VERIFY concerns, not just guess
- Only report confirmed issues, not hypotheticals
- If everything looks good, say so — don't manufacture problems
</rules>
