<!--
TEMPLATE — Implementation Report (the output audit-implement produces at step_5_report).

How to use:
1. Copy the "Implementation Report" block below into your chat response after all
   group agents finish (do NOT save it as a file — this is a chat-native report,
   unlike audit-global's consolidated report which is written to disk).
2. Fill every {{PLACEHOLDER}}. Delete this comment block before sending.
3. One row per changed file in "Files Changed" — merge across agents if two agents
   touched the same file (that overlap should also be flagged to the user, see note).
4. If any group was skipped entirely (no valid files, agent failure), say so under
   "Groups processed" rather than silently omitting it from the count.
5. Run `scripts/validate.sh` against a saved copy of this block if you want a
   mechanical check that no required section was dropped.
-->

## Implementation Report

**Audit type:** {{AUDIT_TYPE}}
<!-- e.g. "css", "bootstrap-migration" — matches the {type} the user invoked -->

**Groups processed:** {{N_GROUPS}}
<!-- Count of group-*.md files an agent was actually spawned for. If a group was
     discovered but skipped (empty file, unreadable), note it here, e.g.
     "4 (1 skipped — group-css-forms.md was empty)" -->

**Severity filter:** {{SEVERITY_FILTER}}
<!-- One of: "CRITICAL + WARNING (default)" / "CRITICAL only" / "CRITICAL + WARNING,
     no SUGGESTION" / "ALL (including SUGGESTION)" — copy the filter text that was
     actually sent to the agents, not just the flag name. -->

**Findings implemented:** {{N_IMPLEMENTED}}

**Findings skipped:** {{N_SKIPPED}} {{SKIP_REASONS_INLINE}}
<!-- Keep reasons terse and grouped, e.g. "(2 — ambiguous fix; 1 — ownership unclear)".
     Every skip an agent reported MUST surface here — do not let an agent's skip
     silently vanish because it wasn't a "real" finding. -->

### Files Changed

<!-- One row per file. If the same file appears under two different groups, list it
     once and note both groups — that overlap is exactly what audit-review checks for. -->
- `{{path/to/file.ext}}` — {{N}} fixes applied ({{one-line summary, e.g. "removed 3 dead selectors, fixed 1 contrast issue"}})
- ...

### Skipped Findings

<!-- Omit this section entirely if nothing was skipped. Otherwise one bullet per
     skipped finding, with enough detail the user can decide whether to fix by hand. -->
- `{{file:line}}` ({{SEVERITY}}) — {{why the agent skipped it}}

### Conflicts / Cross-Group Overlap

<!-- Omit if none. List any file touched by more than one group's agent, or any
     agent-reported conflict (two findings suggesting contradictory fixes). Point the
     user at `/audit-review {{AUDIT_TYPE}}` to resolve before committing. -->
- `{{path/to/file.ext}}` — touched by {{group-a}} and {{group-b}}: {{what each changed}}

### Screenshots

<!-- Omit if screenshots were skipped (no dev URL / no playwright-cli). -->
Before: `code-review/reviews/{{AUDIT_TYPE}}-audit/screenshots/before-implement/`
After: `code-review/reviews/{{AUDIT_TYPE}}-audit/screenshots/after-implement/`

---

Review with `git diff`, then run `/audit-review {{AUDIT_TYPE}}` before committing.
<!-- Always end on this line (or the no-screenshots equivalent) — it's the handoff to
     the next skill in the pipeline (audit-review), not just a suggestion to commit. -->
