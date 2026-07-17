---
name: audit-implement
description: "Implements fixes from audit group reports in parallel. Each group-*.md file gets its own agent that reads the findings and applies the fixes. Use after running an audit pipeline."
argument-hint: "[type] [options] — e.g. 'css', 'bootstrap', 'css --critical-only', 'css group-css-layout'"
user-only: true
allowed-tools: Agent, Bash, Read, Write, Edit, Grep, Glob, Bash(playwright-cli:*)
---

<objective>
Read audit group reports from `code-review/reviews/{type}-audit/group-*.md` and spawn parallel agents to implement the fixes described in each report. Each agent handles one group file independently.

Before any changes: capture before-screenshots.
After all agents complete: capture after-screenshots.
</objective>

<quick_start>
1. Parse the argument to get the audit type
2. Find all group report files
3. Capture before-screenshots
4. Spawn one agent per group report (parallel)
5. Capture after-screenshots
6. Summarize what was changed
</quick_start>

<argument_parsing>
| Argument | Behavior |
|----------|----------|
| `css` | Implement all group reports from `code-review/reviews/*css*-audit/` |
| `css --critical-only` | Only implement CRITICAL findings |
| `css --no-suggestions` | Implement CRITICAL and WARNING, skip SUGGESTION |
| `css --all` | Implement ALL findings including SUGGESTION |
| `css group-css-layout` | Only implement fixes from that specific group file |
| `css --dry-run` | Show what would be implemented without making changes |
| (empty) | List available audit types that have group reports |
</argument_parsing>

<dynamic_context>
Available audit reports:

```
!`for dir in code-review/reviews/*/; do type=$(basename "$dir" | sed 's/-audit$//'); count=$(ls "$dir"group-*.md 2>/dev/null | wc -l | tr -d ' '); [ "$count" -gt 0 ] && echo "$type: $count group reports"; done 2>/dev/null || echo "(no audit reports found)"`
```
</dynamic_context>

<steps>

<step_1_discover_reports>
Find all group report files for the requested audit type:

```
code-review/reviews/{type}-audit/group-*.md
```

List them with file sizes. If a specific group was requested in the argument, filter to just that one.

If no reports found, tell the user to run the audit first: `/audit-global {type}` or `/audit {type}`
</step_1_discover_reports>

<step_2_before_screenshots>
If `playwright-cli` is available and there's a local dev URL detectable (from `.env` APP_URL, or existing screenshot config):

Capture before-screenshots in `code-review/reviews/{type}-audit/screenshots/before-implement/`

If no dev URL or playwright not available, skip gracefully.
</step_2_before_screenshots>

<step_3_spawn_agents>
For each group report, spawn an Agent with this prompt template:

```
You are implementing fixes from a code audit report. Read the audit report and apply the fixes.

## Instructions

1. Read the audit report at `{report_path}`
2. For each finding in the report:
   - Read the affected file(s)
   - Understand the issue and the suggested fix
   - Apply the fix
   - {severity_filter}
3. After all fixes are applied, list what you changed (file, line, what was fixed)

## Rules
- DO NOT change any logic or behavior — only fix what the audit identified
- If a fix is ambiguous or could break something, SKIP it and note why
- Keep changes minimal — only fix what's in the report
- For search-and-replace fixes: apply exactly as described
- For dead code: remove it entirely, don't comment it out
```

**Severity filter options** (based on argument):
- Default: "Implement CRITICAL and WARNING findings. Skip SUGGESTION unless it's a simple search-and-replace."
- `--critical-only`: "Only implement CRITICAL findings. Skip WARNING and SUGGESTION."
- `--no-suggestions`: "Implement CRITICAL and WARNING findings. Skip all SUGGESTION findings."
- `--all`: "Implement ALL findings including SUGGESTION."

**Launch all agents in parallel** using the Agent tool.
</step_3_spawn_agents>

<step_4_after_screenshots>
After all agents complete, capture after-screenshots in:
`code-review/reviews/{type}-audit/screenshots/after-implement/`
</step_4_after_screenshots>

<step_5_report>
Fill `template.md` and post it in chat (this report is chat-native — don't save it to
disk unless the user asks). See `examples/sample.md` for a filled-out reference.

Point the user at `/audit-review {type}` before they commit — the parallel agents
each only saw their own group.
</step_5_report>

</steps>

<rules>
- Launch agents in PARALLEL — each group report is independent
- Default to CRITICAL + WARNING — skip SUGGESTION unless explicitly requested
- NEVER consolidate — each group report is implemented independently
- If an agent reports conflicts or ambiguous fixes, surface these to the user
</rules>

<bundled_resources>
- `template.md` — skeleton for the step 5 Implementation Report. Fill it, don't
  freehand the report.
- `reference.md` — read when: parsing a `group-*.md` file's exact table format,
  combining severity flags with a group-name filter, working out screenshot
  detection order, or hitting an edge case (missing group file, stale line number,
  cross-group file overlap, ambiguous fix). Covers the full severity decision table
  and the failure-mode table for this skill.
- `examples/sample.md` — one complete worked run (`css`, 2 groups, 1 skip,
  screenshots on) showing the filled report end to end.
- `scripts/validate.sh` — mechanical check that a saved report has every required
  section and no leftover `{{PLACEHOLDER}}`. Run it if you save a report to a file;
  optional for the normal chat-only flow.
</bundled_resources>
