<!--
Primary output shell for /blueprint-review. This is a CHAT-OUTPUT template,
not a file you write to disk — the skill presents this in its response,
then applies CRITICAL/HIGH (and surgical MEDIUM) fixes directly to the
blueprint file itself via Edit.

Two variants below:
  1. Single-file report — one blueprint, the normal case.
  2. Batch summary — printed once ALL per-file agents (each of which
     produced their own Variant 1 report in their own turn) have returned.

Delete inline HTML comments as you fill each section. Don't fill a
section you have no findings for by inventing content — write "None
found" / "No issues" instead; a clean bill of health is itself signal
(see SKILL.md tips).
-->

# Variant 1 — Single-file report

```markdown
# Blueprint Review: [Blueprint Name]

<!-- Use the blueprint's own title or filename, not the skill name. -->

## Summary

| Severity | Count | Experts |
|----------|-------|---------|
| CRITICAL | N     | [which experts found them, comma-separated] |
| HIGH     | N     | [...] |
| MEDIUM   | N     | [...] |

<!-- LOW findings exist in expert reports but are never auto-fixed and
don't get their own row here — fold a LOW count into the relevant
finding's write-up below instead of a table row, or omit if none. -->

## Experts Dispatched

- [x] [expert-name] — [relevant because: which part of the blueprint/stack triggered it]
- [ ] [expert-name] — [skipped: not in this stack — one clause why]

<!-- List every candidate you considered from the expert-selection table
in reference.md, not just the ones you dispatched — the unchecked rows
are what let a reader verify you didn't skip something relevant. -->

## CRITICAL Findings

### [C1] [Title] (Step N — found by: expert-name)
[Description of the issue, why it's critical, and what needs to change.
One paragraph — this is a report, not the fix itself.]

### [C2] ...

<!-- "None found" if empty — do not delete the heading. -->

## HIGH Findings

### [H1] [Title] (Step N — found by: expert-name)
[Description]

## MEDIUM Findings

### [M1] [Title] (Step N — found by: expert-name)
[Description]

## Cross-Expert Conflicts

<!-- Only appears when two experts' recommendations contradict each
other (e.g. CSS expert says "add text-align", Bootstrap expert says
"that fights the utility class already there"). See reference.md
"Cross-expert conflict resolution" for how to pick a side. -->

[Conflict description, or "None"]

## Architecture Review

<!-- Your own pass from step_4 — dependency graph correctness, file
conflicts between steps, rollback feasibility, scope creep, missing
steps, completeness. Not attributed to an expert agent. -->

[Findings, or "No structural issues found"]

## Recommendation

- [ ] **Ready to execute** — all CRITICAL/HIGH issues fixed, blueprint updated
- [ ] **Fix first** — N issues could not be auto-fixed (explain why)
- [ ] **Redesign needed** — fundamental architecture issue found that can't be patched

<!-- Exactly one box checked. -->

## Fixes Applied

<!-- What actually changed in the blueprint FILE (not the chat report).
List by finding ID: "C1 — fixed inline", "M3 — added Review note instead
of a structural edit (see step_6 rule 3)", etc. -->

[Summary of edits made to the blueprint]
```

---

# Variant 2 — Batch summary

<!-- Printed after all per-file review agents return, in batch mode
(directory argument). Each row's Critical/High/Medium counts come from
that file's own Variant 1 report — this table doesn't replace those
reports, it indexes them. -->

```markdown
## Batch Review Summary

| Plan | Experts | Critical | High | Medium | Status |
|------|---------|----------|------|--------|--------|
| [file] | N | N | N | N | Fixed |
| [file] | N | N | N | N | Fixed |

Total: N plans reviewed, N CRITICAL fixed, N HIGH fixed
```

<!-- "Status" column values: "Fixed" (all CRITICAL/HIGH resolved),
"Fix first" (some issues couldn't be auto-fixed), "Failed" (the agent
for that file didn't return — see reference.md "Partial batch failure"
for how to handle and still report the rest). -->
