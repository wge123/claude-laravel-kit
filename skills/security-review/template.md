<!--
TEMPLATE USAGE
This is the skeleton for a Security Review — the artifact this skill produces when
asked to review, audit, or pre-deploy-gate a feature, PR, endpoint, or codebase.
Copy this file, fill every <...> placeholder, delete rows/sections that are genuinely
N/A (state why in the Notes column rather than silently removing them), and delete
these comment blocks before sharing the result.

Severity scale (use consistently):
  Critical — exploitable now, direct data/account/secret compromise, fix before merge
  High     — exploitable with modest effort or specific conditions, fix before merge
  Medium   — defense-in-depth gap, fix before deploy or next sprint
  Low      — hardening/best-practice, track but not blocking
  Info     — observation, no action required

Status values: Pass | Fail | N/A

If this is a Laravel/PHP project, use the `laravel-security` skill's template instead —
its category list (policies, Form Requests, Sanctum, RLS-equivalents) replaces this one.
-->

# Security Review — <feature / PR / endpoint name>

**Reviewed by:** <name or "claude">
**Date:** <YYYY-MM-DD>
**Scope:** <files, routes, or PR link covered by this review>
**Out of scope:** <anything explicitly not reviewed, and why>

## Scope

<!-- 1-3 sentences: what changed, what it touches (auth? file uploads? new API surface?
     payments? PII? third-party integration?), and why it warranted a security pass. -->

## Findings

<!-- One row per category that applies. Keep every category even if Pass/N/A — an
     explicit Pass/N/A is signal that it was checked, not skipped. Add rows for
     categories not listed here if the feature needs them (e.g. Webhooks, WebSockets,
     GraphQL, SSRF surface). Category order follows SKILL.md's checklist. -->

| Category | Status | Severity | Notes / Fix |
|---|---|---|---|
| Secrets Management | <Pass/Fail/N/A> | <sev or —> | <env vars used, no hardcoded keys, .env.local gitignored, no secrets in git history> |
| Input Validation | | | <schema library used (zod/etc), whitelist not blacklist, file upload size/type/extension checked> |
| SQL Injection Prevention | | | <parameterized queries / ORM used, no string-concatenated SQL> |
| Authentication | | | <token storage mechanism (httpOnly cookie vs localStorage), session lifetime, revocation path> |
| Authorization | | | <role/permission checks before sensitive operations, on every mutating endpoint> |
| XSS Prevention | | | <user HTML sanitized (DOMPurify/etc), no unsafe dangerouslySetInnerHTML, CSP present> |
| CSRF Protection | | | <CSRF tokens on state-changing requests, SameSite cookie attribute> |
| Rate Limiting | | | <applied to all API endpoints, stricter limits on expensive/auth operations, IP+account keyed> |
| Sensitive Data Exposure | | | <no secrets/PII in logs, generic error messages to clients, stack traces server-side only> |
| Row Level Security (Supabase, if applicable) | | | <RLS enabled on tables holding user data, policies scoped to auth.uid()> |
| Security Headers / CSP | | | <CSP, X-Frame-Options, HSTS configured for this route/app> |
| CORS | | | <allowed_origins not wildcarded on authenticated/credentialed routes> |
| Dependency Security | | | <npm audit clean or documented exceptions, lock file committed> |
| Blockchain / Wallet Signatures (if web3) | | | <see references/blockchain-security.md; N/A for non-web3 projects> |

## Overall Verdict

<!-- One of: APPROVED / APPROVED WITH FOLLOW-UPS / BLOCKED
     One sentence on why. -->

**Verdict:** <APPROVED | APPROVED WITH FOLLOW-UPS | BLOCKED>

<one-sentence rationale>

## Follow-up Actions

<!-- Only items that are NOT blocking merge/deploy. Blocking items belong in Findings
     with severity Critical/High and the verdict should be BLOCKED until resolved. -->

- [ ] <owner> — <action> (severity: <Medium/Low>)
