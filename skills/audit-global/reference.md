# audit-global — Reference

Deeper detail that would clutter `SKILL.md`'s workflow steps. Read this when you hit
one of the situations below; you don't need it for a routine run.

## 1. `audit-orchestrator.sh` — complete flag reference

| Flag | Arg | Default | Effect |
|------|-----|---------|--------|
| `-n`, `--max-parallel N` | int | `4` | Concurrent `claude -p` sessions in Phase 1. Each session is a full Opus context — see §5 for tuning. |
| `-m`, `--model MODEL` | string | `opus` | Passed to every `claude -p` call (group reviews AND consolidation). |
| `-o`, `--output DIR` | path | `reviews/{type}-audit` (relative to `code-review/`) | Where `group-*.md` and the consolidated report land. |
| `--dry-run` | — | off | Prints the plan (groups, file counts, would-be `claude` invocations) without spawning any process. Always run this before a real pass. |
| `--consolidate-only` | — | off | Skips Phase 1, re-runs Phase 2 against existing `group-*.md` files. Use after manually editing a group report. Mutually exclusive with `--skip-consolidate`. |
| `--skip-consolidate` | — **on by default** | on | Runs group reviews only. Consolidation is opt-in — pass `--consolidate` to enable it in the same run. |
| `--consolidate` | — | off | Explicitly enables Phase 2 in a normal run (overrides the `--skip-consolidate` default). |
| `--skip-screenshots` | — | off | Skips Phase 0 even when `BASE_URL`/`SCREENSHOT_PAGES` are configured. |
| `-l`, `--list` | — | — | Lists groups + file counts (with a `!` marker for groups containing missing files) and exits. Doesn't require `claude` CLI to be present. |
| `[SECTION ...]` | positional | all sections | Substring-matched against section names. `./css-audit.sh layout` matches `css-layout`, `css-layout-mobile`, etc. Errors out (listing valid names) if a given substring matches nothing. |

Non-obvious behavior:
- **Consolidation defaults OFF.** `--skip-consolidate=true` is the script's baked-in default — a plain `./audit.sh` run produces only `group-*.md` files. If the user expects one consolidated report, you must pass `--consolidate`.
- Section matching is substring, not exact — a short substring can match more groups than intended. `--list` first if unsure.
- `--dry-run` short-circuits before the `claude` CLI existence check, so it works even without the CLI installed — useful for validating configs in CI or on a machine without `claude`.

## 2. `{type}-audit-sections.conf` grammar

```
# Comment lines start with # and are ignored anywhere in the file.
# Blank lines are ignored.

[section-name]
path/relative/to/project/root.ext
another/file.ext

[another-section]
...
```

- Section headers: `[name]` alone on a line. Name becomes the `group-{name}.md` output filename and the CLI section-matching token — keep it kebab-case and prefixed with the audit type (`css-layout`, not `layout`).
- File paths: one per line, **relative to the project root** (the directory containing `code-review/`), no leading `./`.
- A file that doesn't exist on disk doesn't break the run — the orchestrator warns (`--list` shows a `!`) and still audits the files that do exist. Zero valid files in a section skips that section with an error, not a crash.
- No nesting, no includes, no wildcards — every file must be listed literally. If a group has 30+ files, either split the group or accept a shallower review (the review prompt tells the reviewer to read every file in full, which gets expensive past ~10 files).

## 3. Common audit-type recipes

Starting points for Step 2 (discovery) and Step 4 (grouping) — adapt, don't copy blindly.

| Audit type | Discovery globs | Typical grouping | Notes |
|---|---|---|---|
| `css` | `**/*.css`, `**/*.scss`, tokens/vars file | By layer: tokens → base → components → layout → pages | Read the `@import` order in the entry stylesheet first — it usually *is* the intended layer order. |
| `accessibility` | `**/*.tsx`, `**/*.vue`, `**/*.blade.php` (anything rendering markup) | By feature/page, not by file type | Checklist should lean on WCAG 2.1 AA + the project's existing ARIA patterns (grep for `aria-`, `role=` first to see what's already idiomatic here). |
| `api-routes` | `routes/**/*.*`, `app/api/**/*.*`, `src/routes/**/*.*`, controller dirs | By resource/domain (auth, billing, users), not by HTTP verb | Cross-reference `api-design` skill conventions if the project doesn't have its own documented API rules. |
| `components` | `**/*.tsx`, `**/*.vue`, `**/*.svelte`, `resources/views/components/**` | By dependency — components that compose each other stay together | Check for a barrel/index file revealing the intended taxonomy before inventing your own. |
| `security` | auth/session code, input handlers, anything touching secrets/env, DB query builders | By attack surface (auth, input validation, secrets, data access) rather than by directory | Pull the checklist from the `security-review` or `laravel-security` skill if installed — don't reinvent OWASP basics. |
| `tests` | `tests/**/*.*`, `__tests__/**/*.*`, `*_test.*`, `*_spec.*` | By the code under test's structure, mirrored | Checklist should audit test *quality* (assertion strength, flakiness, coverage gaps) not just presence. |
| `performance` | Hot-path modules identified via README/CLAUDE.md, N+1-prone data access, bundle entry points | By bottleneck class (query patterns, render performance, bundle size) | Needs the project's own perf budget/targets if documented — otherwise state assumptions explicitly in the checklist. |

## 4. Grouping strategy decision table (Step 4 detail)

| Signal you found in Step 3 | Use this strategy |
|---|---|
| Clear directory layers (`core/`, `components/`, `pages/`) with one-way dependency | **By layer** |
| Directory tree organized around product features (`auth/`, `billing/`) | **By feature** |
| Flat directory, files differ by role (forms vs. tables vs. modals) | **By function** |
| Heavy cross-file imports that don't follow the directory tree | **By dependency** — group importer with imported regardless of folder |
| No clean signal, audit type is broad (e.g. general "code quality") | Default to **by directory**, cap at 8 files/group, note the ambiguity to the user |

## 5. Model and parallelism guidance

- **Model**: `opus` is the default for a reason — this is a deep, checklist-driven review, not a quick lint. Only drop to a faster model when the user explicitly wants a cheap/quick pass, and say so when you do.
- **`MAX_PARALLEL`**: default `4`. Each concurrent session is a full `claude -p` process with its own context. Raise it (`-n 8`) only for large audits (12+ groups) on a machine/account with headroom; watch for rate-limit failures in the `[Failed: ...]` output — if several groups fail back-to-back, lower `MAX_PARALLEL` and re-run just the failed sections by name.
- Group reviews are independent and stateless — a failed group can always be re-run individually (`./audit.sh {failing-section-name}`) without redoing the others.

## 6. Failure modes & troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `Config file not found` | Wrong cwd, or plan mode never ran | Run from project root; run plan mode if `code-review/{type}-audit-sections.conf` doesn't exist |
| `No sections found in ...conf` | Empty or malformed `.conf` (no `[section]` headers) | Check the file follows the grammar in §2 |
| `Claude Code CLI not found` | `claude` not on `$PATH` for the shell the script runs in | Confirm `command -v claude` works in a plain (non-Claude-Code) terminal — the orchestrator shells out, it isn't calling back into the current session |
| Section shows `!` in `--list` | One or more files in that section don't exist on disk | Paths in `.conf` are project-root-relative — check for typos or files that moved/were deleted since planning |
| `No files found for section: X — skipping` | Every file in that section is missing | Regenerate that section's file list; the project likely changed since plan mode ran |
| Several groups `Failed` in a row | API rate limiting from too much parallelism, or `MODEL` name invalid for the account | Lower `-n`, verify `-m` against `claude --help`, re-run just the failed sections |
| `playwright-cli not found — skipping screenshots` | Expected fallback, not an error | Only worth fixing if the user actually wants before/after screenshots — install `playwright-cli` or ignore |
| Consolidated report is empty/short despite valid group reports | Consolidation was skipped (`--skip-consolidate` is the default!) | Re-run with `--consolidate-only` (or `--consolidate` on the next full run) |
| `group-*.md` files exist but report unfilled `{{PLACEHOLDER}}` tokens | The prompt template wasn't fully filled during plan-mode generation (Step 5/6) | Re-check the generated `prompts/review_{type}-expert.md` for leftover `{{...}}` — `scripts/validate.sh` catches this |
