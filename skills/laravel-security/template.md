<!--
TEMPLATE USAGE
This is the skeleton for a Laravel Security Review — the artifact this skill produces
when it's asked to harden or audit a feature, PR, endpoint, or pre-deployment checklist.
Copy this file, fill every <...> placeholder, delete rows/sections that are genuinely
N/A (state why in the Notes column rather than silently removing them), and delete these
comment blocks before sharing the result.

Severity scale (use consistently):
  Critical — exploitable now, direct data/account compromise, fix before merge
  High     — exploitable with modest effort or specific conditions, fix before merge
  Medium   — defense-in-depth gap, fix before deploy or next sprint
  Low      — hardening/best-practice, track but not blocking
  Info     — observation, no action required

Status values: Pass | Fail | N/A
-->

# Laravel Security Review — <feature / PR / endpoint name>

**Reviewed by:** <name or "claude">
**Date:** <YYYY-MM-DD>
**Scope:** <files, routes, or PR link covered by this review>
**Out of scope:** <anything explicitly not reviewed, and why>

## Scope

<!-- 1-3 sentences: what changed, what it touches (auth? file uploads? new API surface?
     payments? PII?), and why it warranted a security pass. -->

## Findings

<!-- One row per category that applies. Keep every category even if Pass/N/A — an
     explicit Pass/N/A is signal that it was checked, not skipped. Add rows for
     categories not listed here if the feature needs them (e.g. Webhooks, Queues). -->

| Category | Status | Severity | Notes / Fix |
|---|---|---|---|
| Authentication | <Pass/Fail/N/A> | <sev or —> | <guard used, token lifetime, revocation path> |
| Authorization (policies/gates) | | | <policy class, route middleware, `$this->authorize` calls verified> |
| Input Validation | | | <Form Request used? rules strict enough? derived fields re-derived server-side?> |
| Mass Assignment | | | <`$fillable`/`$guarded` reviewed, no `unguard()`> |
| CSRF | | | <`VerifyCsrfToken` intact, SPA stateful domains correct> |
| File Uploads | | | <MIME/extension/size validated, storage disk non-public, malware scan if required> |
| Rate Limiting | | | <throttle applied to auth/write endpoints, limiter keyed correctly> |
| Secrets & Credentials | | | <no secrets in code/logs/git history, rotation plan if exposed> |
| Encrypted Attributes | | | <sensitive columns cast `encrypted`, no plaintext fallback> |
| Security Headers | | | <CSP/HSTS/X-Frame-Options present and correct for this route> |
| CORS | | | <`allowed_origins` not wildcarded for authenticated routes> |
| Logging & PII | | | <no passwords/tokens/PII in logs, redaction verified> |
| Dependency Security | | | <`composer audit` clean, no known-vulnerable packages pinned> |
| Signed URLs | | | <used where appropriate, expiry sane, `signed` middleware present> |

## Overall Verdict

<!-- One of: APPROVED / APPROVED WITH FOLLOW-UPS / BLOCKED
     One sentence on why. -->

**Verdict:** <APPROVED | APPROVED WITH FOLLOW-UPS | BLOCKED>

<one-sentence rationale>

## Follow-up Actions

<!-- Only items that are NOT blocking merge/deploy. Blocking items belong in Findings
     with severity Critical/High and the verdict should be BLOCKED until resolved. -->

- [ ] <owner> — <action> (severity: <Medium/Low>)
