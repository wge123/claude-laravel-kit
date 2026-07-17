# Build Fix Summary

<!-- This is the Step 5 output of SKILL.md. Fill it in once the fix loop ends
     (loop exhausted, guardrail stop, or all errors cleared) and post it
     directly in chat as your final response. Only save it to a file when the
     run explicitly needs a persisted artifact (e.g. an autopilot manual-queue
     note) — in that case, run scripts/validate.sh against the saved file. -->

**Build system:** <!-- e.g. "npm (tsc --noEmit)", "composer (phpstan)" — name the tool + exact check, not just the language -->
**Build command:** `<!-- the exact command you ran to detect and reverify errors -->`
**Started with:** <!-- N --> errors across <!-- M --> files

## Fixed (<!-- count -->)

<!-- One line per fixed error: `path:line` — root cause → fix applied.
     Omit this whole section if the count is zero. -->
- `path/to/file.ts:42` — <!-- root cause, one clause --> → <!-- fix applied, one clause -->

## Remaining (<!-- count -->)

<!-- Errors NOT resolved, with the reason. Every guardrail stop from SKILL.md
     Step 4 (fix made things worse / same error after 3 attempts / needs
     architectural change / missing dependency) lands here — don't silently
     drop them. Omit this section only if count is zero. -->
- `path/to/file.ts:88` — <!-- error text --> — <!-- why stopped, referencing the specific guardrail --> 

## New errors introduced

<!-- The regression signal. Should read "None." in the common case — say so
     explicitly, never leave this section blank. If non-empty, lead with it,
     don't bury it under Fixed. -->
None.

## Next steps

<!-- Concrete, actionable items for a human to close out anything in
     "Remaining" — exact commands where possible ("run `npm install
     @types/foo`"), or the specific decision needed ("widen Job.status enum
     vs. narrow the caller in JobController"). One line per item. Omit if
     Remaining is empty. -->
-
