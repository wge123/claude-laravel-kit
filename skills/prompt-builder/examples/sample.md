# Worked example

**User input:**
> can you write me a prompt to get claude to review my react component, i want it thorough but not nitpicky about style since we have a linter

**Skill output:**

## Recommended approach
Consider the `code-review` skill if you want it run now — but here's a reusable prompt:

## Prompt
```
[INTENT]
Review the attached React component for correctness, performance, and accessibility so I can ship with confidence.

[CONTEXT]
- React 18 + TypeScript, functional components with hooks.
- ESLint + Prettier already enforce style and formatting.
- Component sits on a high-traffic dashboard page.

[REQUIREMENTS]
- Real bugs: bad hook deps, stale closures, missing keys, race conditions.
- Perf footguns: unnecessary re-renders, missing memoization where it matters.
- A11y: missing labels, keyboard traps, ARIA misuse.

[CONSTRAINTS]
- Skip style/formatting nits — linter handles those.
- Skip pure preference (naming, file structure) unless it causes a bug.
- Do not rewrite. Point to lines.

[SUCCESS CRITERIA]
- Every finding cites a line or block.
- Each finding has severity: CRITICAL / HIGH / MEDIUM.
- If no CRITICAL or HIGH, say so explicitly.

[OUTPUT]
Markdown grouped by severity (CRITICAL first). For each finding: one-line summary, line ref, why it matters, suggested fix. No preamble.
```

## Why this works
- **Intent** has a "so that" — the model knows the goal, not just the task.
- **Constraints** disable the failure mode the user named (style nitpicking).
- **Success criteria** are checkable (severity, line refs) so the user knows when to stop iterating.
- **Output** is pinned, so the response is scannable on first read.
- Routed to `code-review` as the faster path if they want it run, not just stored.

---

Why this example is representative: the user's ask was short and slightly
informal, had one clear constraint buried in it ("not nitpicky... since we
have a linter"), and named no stack details explicitly — the drafted prompt
had to infer React/TypeScript from context and mark the routing option
(`code-review`) without inventing it. That's the median case this skill
handles: enough signal to skip the question cap, not enough to skip the
inference work.
