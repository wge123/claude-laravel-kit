# Troubleshooting & Failure Modes

Common errors, their root causes, and the fix. Read this when a command fails, an
element can't be found, or a session behaves unexpectedly.

## Decision table

| Symptom | Likely cause | Fix |
|---|---|---|
| `click e5` / `fill e5` errors "ref not found" | The ref is stale — a `snapshot` (implicit or explicit) since the ref was captured re-numbered elements | Run `playwright-cli snapshot` again and use the fresh ref. Never reuse refs across a `goto`, `reload`, `go-back`/`go-forward`, or a page navigation triggered by a click. |
| Click/fill times out on an element that "looks" present in the last snapshot | Page re-rendered after an async load (SPA route change, XHR-driven content) and the ref map shifted, or the element is behind an overlay/modal | Re-snapshot immediately before the action instead of trusting an older snapshot; check for a modal/overlay in the new snapshot. |
| `open` hangs or never returns | A JS `confirm()`/`alert()`/`beforeunload` dialog is blocking the page and nothing is handling it | Run `playwright-cli dialog-accept` or `dialog-dismiss` — dialogs pause all other commands until explicitly resolved. |
| Action fires but nothing visibly changes | Command targeted the wrong tab | `playwright-cli tab-list` to see open tabs, `tab-select <index>` to switch, then retry. |
| Second `open` in the same session errors or reuses stale state | A browser is already running under this session name | `playwright-cli close` (or `-s=NAME close`) before reopening, or use a different `-s=` name for a parallel session. |
| Commands from a previous run still affect a "fresh" `open` | Session used `--persistent` or `--profile=` and disk state (cookies, localStorage) carried over | Expected behavior for persistent profiles. Use `delete-data` to wipe it, or omit `--persistent` for a clean in-memory session. |
| `close` / `close-all` doesn't free resources, processes linger | Crashed or orphaned browser process (daemon didn't exit cleanly) | `playwright-cli kill-all` — forceful, use only when `close-all` doesn't work. |
| `route` mock never fires | Glob pattern doesn't match the actual request URL (query string, redirect target, or subdomain differs) | `playwright-cli route-list` to confirm the pattern is registered, then loosen the glob (e.g. `**/api/users*` instead of `**/api/users`). |
| `eval` / `run-code` returns `undefined` unexpectedly | Arrow function has no `return` statement | Every `eval`/`run-code` snippet must explicitly `return` a value to get one back. |
| Screenshot/PDF file "not found" after the command reported success | Relied on default auto-generated timestamped filename and looked in the wrong place | Auto-named artifacts land in `.playwright-cli/` with a timestamp. Pass `--filename=` whenever the artifact needs a predictable path (see SKILL.md note on this). |
| `state-load` doesn't seem to restore login | State was loaded but the page wasn't (re)navigated afterward | `state-load` only updates the browser context; follow it with `open <url>` (or `reload`) so the page picks up the restored cookies. |

## `open` — full flag reference

| Flag | Effect |
|---|---|
| `--browser=chrome\|firefox\|webkit\|msedge` | Choose the browser engine. Default is Chromium. |
| `--extension` | Connect to an already-running browser via the Playwright browser extension instead of launching a new one. |
| `--persistent` | Persist the profile to disk (auto-generated directory) instead of the default in-memory profile. |
| `--profile=/path` | Use a specific persistent profile directory (implies persistence). Only use an explicit path when the user asks for one — otherwise prefer `--persistent`. |
| `--config=file.json` | Load a Playwright config file for context options (viewport, geolocation defaults, etc). |
| `--headed` | Show the browser window (session-management default may already be headed; check your environment). |

## Session hygiene checklist

- Every session opened with `open` should end with `close` (or `close-all` for a batch). An unclosed session leaks a browser process.
- Prefer named sessions (`-s=`) whenever more than one browser is needed concurrently — omitting `-s` on parallel work causes commands to collide on the same default session.
- If a session becomes unresponsive and `close`/`close-all` don't return, `kill-all` is the escape hatch — it kills all daemon processes, including ones you may still want, so use it only when targeted cleanup fails.

## Refs are not stable identifiers

`e1`, `e2`, ... are only valid for the snapshot they came from. Any of the following invalidates the ref map and requires a fresh `snapshot`:
- `goto`, `reload`, `go-back`, `go-forward`
- A click/action that itself triggers navigation
- Significant DOM mutation (content loading in, a modal opening/closing)

When in doubt, snapshot again — it's cheap and the alternative is a confusing "ref not found" failure several steps later.
