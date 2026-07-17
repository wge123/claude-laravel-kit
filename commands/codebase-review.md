# Codebase Review

Scan the codebase for improvement opportunities and surface the top findings.

**This command dispatches an agent to do the heavy analysis.** Only the curated
summary comes back to this conversation — the scanning happens in a subprocess
to preserve context.

## How to run

Launch an Explore agent (subagent_type: "Explore") with thoroughness "very thorough"
and this prompt:

```
Analyze this codebase for improvement opportunities. Focus on things that actually
matter — not lint-level nits. Look for:

1. **Architectural debt** — patterns that will cause pain as the codebase grows
   (tight coupling, god classes, circular dependencies, missing abstractions)

2. **Inconsistency** — the same thing done different ways across the codebase
   (naming conventions, error handling patterns, data access patterns, UI patterns)

3. **Risk areas** — code that's fragile, untested, or overly complex
   (high cyclomatic complexity, no test coverage on critical paths, hardcoded values)

4. **Dead code** — unused files, functions, routes, or config that should be cleaned up

5. **Performance** — obvious N+1 queries, missing indexes, unbounded queries,
   expensive operations in hot paths

Read CLAUDE.md for project conventions and known patterns. Check the project
structure, key files, and sample code across different areas.

**Output format — keep it short:**

Return ONLY the top 5 findings, ranked by impact. For each:

```
### [N]. [Short title]
**Category:** [Architectural debt | Inconsistency | Risk area | Dead code | Performance]
**Where:** [file paths or pattern locations]
**What:** [2-3 sentences: what the issue is and why it matters]
**Effort:** [Low | Medium | High]
```

Do not return more than 5 findings. Do not include minor style issues.
Do not suggest adding documentation or comments.
Prioritize things that affect correctness, maintainability, or developer velocity.
```

## After the agent returns

Present the 5 findings to the user. Then say:

"Pick a number to discuss, or start a `/brainstorming` session to explore any of these."
