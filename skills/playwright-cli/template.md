# Browser Automation Task Report

<!--
Fill this in after finishing a non-trivial playwright-cli task (multiple
commands, a form/flow, extraction, or anything the user will want to check
without re-running it themselves). Skip it for a single one-off command like
"screenshot this page" — just report the result inline instead.

Keep it a completion report, not a transcript: collapse repeated
snapshot/click pairs into one logical step, don't paste every raw command.
-->

## Goal
<!-- One sentence: what the user asked for. -->

## Session
<!-- Session name used (-s=NAME), or "default" if -s was omitted.
     Note the browser engine only if it was non-default (--browser=...)
     and whether the profile was persistent. -->

## Steps
<!-- Numbered list of the key actions taken, each with the command(s) that
     did it. Skip pure snapshot calls unless the snapshot itself was the
     point (e.g. confirming page state before a decision). -->
1. `playwright-cli open <url>`
2.

## Artifacts
<!-- Every file the task produced: screenshots, PDFs, videos, traces, saved
     storage state, snapshot YAML. Omit this section entirely if none were
     produced. Use the actual path playwright-cli reported — don't guess it.
     If the artifact is a deliverable (not just a debugging aid), it should
     have been saved with --filename=/an explicit path rather than the
     default auto-generated timestamped name; note it if it wasn't. -->
| Type | Path | Notes |
|---|---|---|
| | | |

## Result
<!-- The payload: extracted data, pass/fail verdict, confirmation an action
     completed. This is what the user actually wanted — put it here, not
     buried inside Steps. -->

## Issues
<!-- Errors hit and how they were resolved: stale refs, dialogs, timeouts,
     retries, elements not found. Omit this section if the run was clean. -->

## Cleanup
<!-- Confirm the session was closed (`close` / `close-all`), or state that it
     was intentionally left open (e.g. a long-lived named session the user
     will keep using) and why. -->
