<!--
Skeleton for the file light-plan writes to .plans/light-plan-<slug>.md.
Fill every placeholder, then delete this comment block (and the inline
<!-- ... --> comments below) before saving the real file — the output file
should contain zero HTML comments.

Filename: .plans/light-plan-<slug>.md
  <slug> = kebab-case, 2-5 words, derived from the objective
  (e.g. "Add crew assignment page" -> light-plan-crew-assignment.md)
-->

# Light Plan: <Title>

<!-- Imperative, human-readable title — not the filename. E.g. "Add crew
assignment drag-drop page". -->

**Date:** <YYYY-MM-DD>
**Branch:** <current git branch, or "none (no git repo)">
**Scope:** single-session

## Objective

<!-- 1-3 sentences. What we're building and why. An outsider should be able
to tell "is this done?" from this paragraph plus the acceptance criteria
below — don't make them read the Scope section to find out what's in. -->

## Acceptance Criteria

<!-- 3-6 checkboxes. Each one must be an observable action + outcome, not a
vibe. "The page works" is not testable. "Clicking Apply filters the table to
show only matching rows" is. See reference.md "Writing testable acceptance
criteria" for the pattern and more good/bad pairs. -->

- [ ] <Concrete, testable criterion>
- [ ] <Concrete, testable criterion>
- [ ] <Concrete, testable criterion>

## Scope

### Files to create

<!-- Omit this subsection entirely if nothing new is created. -->

- `path/to/new/file` — <purpose>

### Files to modify

- `path/to/existing/file` — <what changes>

### Routes / endpoints (if applicable)

<!-- Omit this subsection entirely for non-API work. -->

- `GET /path` — <description>
- `POST /path` — <description>

### Out of scope

<!-- Explicit non-goals. This is what stops the plan (and post-flight test
steps) from creeping into adjacent work. Always include at least one line —
"nothing excluded" is itself a decision worth stating if scope is genuinely
that narrow. -->

- <What NOT to touch or implement>

## Key Decisions

<!-- Architectural or technical choices made upfront, so a fresh session (or
post-flight) doesn't second-guess them. Omit the section if there are
genuinely none — don't pad it. -->

- <Decision> — <one-clause why>

## Risk Areas

<!-- Known pitfalls, project-specific gotchas, tricky integrations. This is
what makes the plan worth writing instead of just starting to code — surface
what you already know will bite. Omit if truly none. -->

- <Risk or gotcha, and what to watch for>

## Manual Test Hints

<!-- This section is what post-flight reads to generate its test plan. Write
each hint as an action + expected result, like a QA script — specific enough
that someone unfamiliar with the change could execute it. -->

- <Action to take> → <expected result>
- <Edge case or failure mode to try> → <expected result>
