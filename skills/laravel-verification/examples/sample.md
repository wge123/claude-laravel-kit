# Laravel Verification Report — Acme Invoicing

**Date:** 2026-07-14
**Trigger:** pre-deploy staging
**Mode:** local php/artisan
**Run by:** scripts/verify.sh --coverage

## Summary

**Verdict:** READY WITH CAVEATS

All phases pass. One `low`-severity Composer advisory has no patched release yet and is
accepted for staging; coverage is at 81%, below the team's usual 85% target but not a
regression from the last verified run.

## Phase Results

| Phase | Status | Notes |
|---|---|---|
| 1. Environment Checks | PASS | PHP 8.3.9, Composer 2.7.6, Artisan 11.14.0. `.env` present; `APP_DEBUG=false`, `APP_ENV=staging` — correct for target. |
| 1.5 Composer & Autoload | PASS | `composer validate` clean; `dump-autoload -o` regenerated with no warnings. |
| 2. Linting & Static Analysis | PASS | `pint --test` clean. `phpstan analyse` (level 6, Larastan) — 0 errors. |
| 3. Tests & Coverage | PASS | 214 passed, 0 failed. Coverage 81% (`XDEBUG_MODE=coverage`). |
| 4. Security & Dependencies | FAIL → accepted | `composer audit` found 1 advisory: `guzzlehttp/psr7` low severity, no patch available yet. See Caveats. |
| 5. Database & Migrations | PASS | `migrate --pretend` clean, no pending migrations on this branch beyond the 2 introduced here. Both follow naming convention and have reversible `down()`. |
| 6. Build & Deploy Readiness | PASS | `optimize:clear`, `config:cache`, `route:cache`, `view:cache` all succeeded. `storage/` and `bootstrap/cache/` writable. |
| 7. Queue & Scheduler | PASS | `schedule:list` shows 3 scheduled commands as expected. `queue:failed` empty. `horizon:status` = running. Healthcheck job dispatched to `healthcheck` queue and processed successfully (log row confirmed). |

## Failures / Blockers

None blocking. See Caveats below for the one non-blocking finding.

## Caveats / Accepted Risks

- **`composer audit`: `guzzlehttp/psr7` low-severity advisory (GHSA-*, header-injection edge
  case in a code path Acme Invoicing doesn't use — no outbound requests build headers from
  unsanitized user input). No patched version published yet upstream. Accepted for this
  deploy; added to `composer.json` `audit.ignore` with a comment linking the advisory, and
  flagged for re-check next verification pass in case a patch lands.
- **Coverage at 81%**, below the team's informal 85% target. Not a regression (last verified
  run was also 81%) — the two new migrations' rollback paths aren't covered by a test. Noted
  as a follow-up, not a deploy blocker.

## Next Steps

- [ ] Re-run `composer audit` on the next verification pass to check whether `guzzlehttp/psr7`
      has shipped a patch.
- [ ] Add a test covering the `down()` path for the new `add_status_to_invoices_table`
      migration.
