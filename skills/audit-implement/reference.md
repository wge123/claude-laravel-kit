# audit-implement — Reference

Deeper detail that SKILL.md deliberately leaves out to stay a lean workflow core.
Read this when: parsing a group report's exact format, handling an edge case not
covered by the happy path, or deciding how flags combine.

## 1. Input contract — the group report format

`group-*.md` files are produced by `audit-global`'s review agents using
`~/.claude/skills/audit-global/templates/review-prompt-template.md`. Every well-formed
group report has this shape — spawned agents should expect it, not guess at it:

```markdown
# {section-name} — Review Findings

## Findings

| File | Severity | Category | Issue | Fix | Systemic? |
|------|----------|----------|-------|-----|-----------|
| `path/to/file:line` | CRITICAL/WARNING/SUGGESTION | {category} | [description] | [concrete fix] | Yes/No |

## Summary

**Health Grade:** A-F
**Top 3 Priorities:** ...
**Quick Wins:** ...
**Systemic Patterns:** ...
```

Implications for implementing agents:
- **The `Fix` column is the source of truth for what to change.** `Issue` is context,
  not instructions — don't improvise beyond what `Fix` describes.
- **`File` may include a line number** (`path/to/file:42`). Treat it as a starting
  point, not a guarantee — line numbers drift if an earlier finding in the same file
  already shifted lines. Re-locate by content when in doubt.
- **`Systemic? = Yes`** findings often repeat across multiple rows (same issue, many
  files). Don't treat repeats as duplicates to dedupe — each row is a distinct file
  that needs the same fix applied.
- **The `Quick Wins` line in Summary** is a strong signal for straightforward
  search-and-replace fixes — useful when triaging SUGGESTION-tier findings under
  `--no-suggestions` (see §2): a "quick win" tagged SUGGESTION is still worth a look
  even when the default filter would skip it.
- A report that has a `## Findings` heading but an **empty table** (all groups
  clean) is valid, not malformed — the agent should report 0 fixes for that group,
  not treat it as a read failure.

## 2. Severity filter — full decision table

| Argument | CRITICAL | WARNING | SUGGESTION | Notes |
|----------|:---:|:---:|:---:|---|
| (none — default) | yes | yes | only if simple search-and-replace | The one filter with judgment built in — agents decide per-finding |
| `--critical-only` | yes | no | no | Use when the audit surfaced a lot of noise and you want a fast, safe first pass |
| `--no-suggestions` | yes | yes | no | Same as default but strict — no SUGGESTION exceptions even for trivial ones |
| `--all` | yes | yes | yes | Use for a final cleanup pass once CRITICAL/WARNING are already committed |
| `--dry-run` | — | — | — | Orthogonal to severity — combine with any of the above; agents report what they *would* do without editing |

`--dry-run` composes with a group-name filter and a severity flag simultaneously,
e.g. `css group-css-layout --critical-only --dry-run`. Parse left-to-right: first
token after the type is either a group name or a flag; flags can appear in any order
after that.

## 3. Group-name filtering

`css group-css-layout` restricts to one report file. Matching is **exact basename**
match against `group-*.md` (minus extension) — not substring, unlike audit-global's
own section matcher which does substring matching on `.conf` section names. If the
user gives a partial name (`css layout`), do a substring match yourself against the
discovered `group-*.md` filenames and confirm the match with the user before spawning
if more than one file matches.

## 4. Screenshot detection

Before/after screenshots are opportunistic, not required. Detection order:
1. `command -v playwright-cli` — if missing, skip silently (no error, just omit the
   Screenshots section from the final report).
2. Dev URL: check `.env` for `APP_URL=`, then `code-review/{type}-audit.sh` if it
   exists (it embeds `BASE_URL` from the audit-global plan step) for a URL already
   proven to work for this project.
3. If no URL found, skip silently — do not prompt the user for one mid-run.

Screenshot naming and location mirror audit-global's convention so `audit-review`'s
Agent 4 (screenshot comparison) can find them without extra wiring:
`code-review/reviews/{type}-audit/screenshots/before-implement/` and
`.../after-implement/`.

## 5. Failure modes

| Situation | Handling |
|---|---|
| No `group-*.md` files found | Stop before spawning anything. Tell the user to run `/audit-global {type}` or `/audit {type}` first. |
| A `group-*.md` file is empty (0 bytes) | Skip that group, note it in "Groups processed" as skipped, don't spawn an agent for it. |
| A finding's `File` path doesn't exist anymore | Agent skips that single finding with reason "file not found — likely renamed/deleted since audit ran", continues with the rest of the report. |
| Two groups both touch the same file | Not a hard error — both agents proceed independently (parallel, no coordination). Surface it in the final report's "Conflicts / Cross-Group Overlap" section; this is exactly what `/audit-review` exists to catch, so don't try to resolve it yourself here. |
| A finding's `Fix` is ambiguous or could change behavior | Agent skips it and states why in its own output — never guess on behavior-changing fixes. This is the one rule that overrides severity filters: a CRITICAL finding with an ambiguous fix still gets skipped. |
| Agent crashes / returns malformed output | Report that group as failed in "Groups processed", don't silently drop it from the count. |
| `playwright-cli` present but the dev server isn't running | Screenshot capture fails per-page; note "before/after screenshots unavailable — dev server unreachable" instead of a partial screenshot set. |

## 6. Pipeline position

`audit-implement` is the middle stage of a three-skill pipeline:

```
audit-global (plan → act)   produces group-*.md reports
        ↓
audit-implement             applies fixes from those reports        ← this skill
        ↓
audit-review                catches cross-group conflicts/regressions
```

Always point the user at `/audit-review {type}` in the final report — the parallel
agents in this skill each see only their own group, so cross-group issues (the
overlap/conflict case in §5) are structurally invisible from here.
