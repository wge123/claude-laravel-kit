<!--
Skeleton for post-flight's final chat response (the "Output Format" section
of SKILL.md). This is conversational output — presented directly to the
user, not saved to a file by default (see reference.md "Saving the report").
Fill every placeholder, delete the inline comments, and drop any subsection
Phase 2/3 genuinely produced nothing for (e.g. no Node project -> no npm
rows; no reviewer dispatched for a domain -> no findings for it). Don't keep
a section just to look complete — an empty CRITICAL tier with "none" in it
is noise post-flight exists to cut.
-->

## Post-Flight: <one-line description of what was verified, e.g. "AdditionalWork list page">

### 1. Automated Check Results

| Check | Status | Details |
|---|---|---|
| <tool run, e.g. "Pint (formatting)"> | <PASS / FAIL / SKIPPED> | <fix applied, error count, or blank> |

<!-- One row per command actually run in Phase 2 (see reference.md stack
detection table for what runs per stack). If a check failed and was
auto-fixed, show the fix in Details ("3 files reformatted, re-ran: PASS") —
don't just show green with no trace it ever failed. If a stack has no test
suite yet, mark SKIPPED with a one-line reason, not FAIL. -->

### 2. Change Summary

<!-- 3-6 bullets, orienting not exhaustive — the diff is the source of
truth, this just tells the human where to look. Pull from `git diff
<base>...HEAD` plus the plan's Scope section. Note here if the plan looked
stale against the actual diff, or if uncommitted changes exist outside the
reviewed diff (see reference.md edge cases). -->

- <What was added/changed, in one line>

### 3. Reviewer Findings

<!-- Group by severity, CRITICAL first (definitions in reference.md).
Omit a tier entirely if nothing was flagged at that level. If no reviewer
agent matched any changed file's stack, say so in one line instead of
leaving the section blank. -->

**CRITICAL**
- `<file>:<line>` — <issue> (<agent that flagged it>)

**HIGH**
- `<file>:<line>` — <issue> (<agent that flagged it>)

**MEDIUM**
- `<file>:<line>` — <issue> (<agent that flagged it>)

### 4. Manual Test Plan

#### Prerequisites
- [ ] <e.g. "Dev server running (`php artisan serve`)">
- [ ] <e.g. "Database seeded / accessible">
- [ ] <e.g. "Logged in as <specific user>", only if relevant>

#### Feature: <Name from the plan's Objective>

**Routes/URLs to visit:**
- `<METHOD> <path>` — <what you should see>

**Interactions to test:**
1. <Concrete action> — expected: <specific outcome>
2. <Concrete action> — expected: <specific outcome>

**Edge cases:**
- <Scenario pulled from the plan's Acceptance Criteria / Manual Test Hints> — expected: <behavior>

<!-- Repeat this Feature block once per feature area touched (see
reference.md "Grouping test steps") — don't merge unrelated features into
one block just because they landed in the same diff. -->

#### CLI Commands to Run (if applicable)

```bash
# <what this verifies>
<command --with-flags>
# Expected output: <what to look for>
```

### 5. Risk Flags

<!-- Project-specific patterns the reviewer agents wouldn't catch generically
-- things you know about THIS codebase (multi-db joins, a fragile
integration, a past incident in this file, a diff that ballooned beyond the
plan's stated scope). Omit the whole section if genuinely none — don't pad
it by restating a Reviewer Finding that already has its own line above. -->

- <Pattern/file> — <why it needs extra scrutiny>
