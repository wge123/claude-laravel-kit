# Worked example

**User input:**
> here's my prompt: "review my code and tell me what's wrong, make it production ready". can you make this better?

**Skill output:**

## Diagnosis
Intent is clear but weak — "production ready" isn't checkable, and there's no context about stack, scope, or what "wrong" means. Most likely failure: the assistant returns a generic checklist instead of a finding-by-finding review.

## Recommended approach
Use this rewrite. If you want it run now, `code-review` is the faster path.

## Rewrite
```
[INTENT]
Review the attached code for correctness and shipping risk so I can decide whether to merge.

[CONTEXT]
# assumed: <stack> + <test framework> — override if wrong.
- This change is going to production this week.
- Linter/formatter already pass.

[REQUIREMENTS]
- Flag correctness bugs: incorrect logic, missing edge cases, unsafe error handling.
- Flag security issues: injection, auth bypass, data leaks.
- Flag shipping risk: missing tests for new branches, breaking API changes.

[CONSTRAINTS]
- Skip style/formatting nits.
- Don't rewrite — point to lines.

[SUCCESS CRITERIA]
- Each finding: severity (CRITICAL / HIGH / MEDIUM), line reference, one-line why, suggested fix.
- If no CRITICAL/HIGH, say so explicitly.

[OUTPUT]
Markdown grouped by severity, CRITICAL first. No preamble.
```

## What changed and why
| Change | Slot | Why |
| --- | --- | --- |
| "Production ready" → checkable severity + line refs | Success criteria | Original was unscorable; new version tells the model when to stop |
| Added stack + recency context | Context | Without it, the review is generic |
| Explicit "skip style" | Constraints | Reviewer would otherwise spend tokens on lint nits |
| Pinned output format | Output shape | Original returned freeform prose; now scannable |
| Marked unknown stack with `# assumed:` | — | User can override in one edit, no question round-trip |
