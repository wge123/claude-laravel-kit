<!--
  Verification report skeleton for the laravel-verification skill.
  Fill every [PLACEHOLDER]. Use one status marker per phase line:
    [PASS]  ran clean
    [FAIL]  ran and failed — must block release, see Notes
    [SKIP]  intentionally not run (say why in Notes — e.g. "no Horizon in this project")
    [N/A]   phase doesn't apply to this project's stack
  Delete this comment block before sending/saving the final report.
-->

# Laravel Verification Report — [PROJECT NAME]

**Date:** [YYYY-MM-DD]
**Trigger:** [pre-PR | post-refactor | pre-deploy staging | pre-deploy production]
**Mode:** [local php/artisan | --sail]
**Run by:** [scripts/verify.sh | manual phase-by-phase]

## Summary

**Verdict:** [READY TO DEPLOY | BLOCKED | READY WITH CAVEATS]

<!-- One or two sentences: what's the headline? Any blocking failure goes here first. -->
[ONE-LINE SUMMARY]

## Phase Results

| Phase | Status | Notes |
|---|---|---|
| 1. Environment Checks | [PASS/FAIL/SKIP/N/A] | [PHP/Composer/Artisan versions; APP_DEBUG/APP_ENV check] |
| 1.5 Composer & Autoload | [PASS/FAIL/SKIP/N/A] | [composer validate / dump-autoload -o result] |
| 2. Linting & Static Analysis | [PASS/FAIL/SKIP/N/A] | [Pint / PHPStan or Psalm level and result] |
| 3. Tests & Coverage | [PASS/FAIL/SKIP/N/A] | [pass/fail count; coverage % if run] |
| 4. Security & Dependencies | [PASS/FAIL/SKIP/N/A] | [composer audit advisory count/severity] |
| 5. Database & Migrations | [PASS/FAIL/SKIP/N/A] | [migrate --pretend / migrate:status result; destructive migrations flagged] |
| 6. Build & Deploy Readiness | [PASS/FAIL/SKIP/N/A] | [cache warmups; storage/bootstrap writability] |
| 7. Queue & Scheduler | [PASS/FAIL/SKIP/N/A] | [schedule:list / queue:failed / horizon:status result] |

## Failures / Blockers

<!-- One subsection per FAIL. Omit this whole section if nothing failed. -->

### [Phase N: short description]

- **Command:** `[the exact command that failed]`
- **Output (relevant excerpt):**
  ```
  [PASTE THE FAILING OUTPUT — trim to the relevant lines]
  ```
- **Root cause:** [WHAT'S ACTUALLY WRONG, not just the symptom]
- **Fix:** [what needs to change, or "blocks release until fixed"]

## Caveats / Accepted Risks

<!-- Things that are technically not clean but were consciously accepted (e.g. a low-severity
     composer audit advisory with no patch yet, a SKIP because Horizon isn't installed).
     Omit if none. -->

- [CAVEAT — what it is, why it's acceptable, who signed off if relevant]

## Next Steps

<!-- Only needed when Verdict is BLOCKED or READY WITH CAVEATS. -->

- [ ] [ACTION ITEM]
