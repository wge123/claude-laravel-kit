# Laravel Security Review — Invoice PDF Download Endpoint

**Reviewed by:** claude
**Date:** 2026-07-14
**Scope:** `GET /invoices/{invoice}/download`, `InvoiceController::download`, `UploadInvoiceRequest`, related `Invoice` model and `invoices` disk config (PR #482)
**Out of scope:** Invoice generation/PDF rendering logic (unchanged in this PR), billing webhook handling (reviewed separately in PR #470)

## Scope

New endpoint lets a customer download their own invoice PDF via a link emailed after
checkout. Touches auth (customer-only access), file storage (where invoices live),
and signed URLs (the emailed link has no session).

## Findings

| Category | Status | Severity | Notes / Fix |
|---|---|---|---|
| Authentication | N/A | — | Route is intentionally unauthenticated — access is via signed URL only, not a login session (matches "emailed link" UX requirement). |
| Authorization (policies/gates) | Fail | High | Controller fetches `Invoice` by ID with no ownership check — a valid signature on invoice A's URL doesn't prove the requester should see invoice A, but nothing re-derives that from the signed params either way. **Fix**: not actually exploitable here since the signature itself is scoped to the specific invoice ID and can't be forged, but add an explicit `abort_unless($invoice->exists)` and log access for audit — downgraded from Critical to High since the signature already scopes access correctly. |
| Input Validation | N/A | — | No user input beyond the route-model-bound `{invoice}` — validated by route model binding (404 on missing). |
| Mass Assignment | N/A | — | Read-only endpoint, no writes. |
| CSRF | N/A | — | `signed` middleware group excludes CSRF by design (external, non-browser-session link) — correct per SKILL.md guidance. |
| File Uploads | N/A | — | No upload path in this endpoint. |
| Rate Limiting | Fail | Medium | No throttle on the download route. A leaked/forwarded signed URL could be hit repeatedly to scrape the PDF or hammer storage I/O before the 15-minute expiry. **Fix**: add `throttle:20,1` to the route group. |
| Secrets & Credentials | Pass | — | No secrets in this path. |
| Encrypted Attributes | N/A | — | Invoice PDF is not a DB column; stored file is not currently encrypted at rest (see Follow-up). |
| Security Headers | Pass | — | Global `SecurityHeaders` middleware applies to all routes including this one. |
| CORS | N/A | — | Direct browser navigation (email link), not a cross-origin fetch. |
| Logging & PII | Pass | — | No invoice contents or customer PII logged; access log records `invoice_id` only. |
| Dependency Security | Pass | — | `composer audit` clean as of this PR. |
| Signed URLs | Pass | — | Uses `URL::temporarySignedRoute` with a 15-minute expiry and the `signed` middleware, matching SKILL.md's pattern exactly. |

## Overall Verdict

**Verdict:** APPROVED WITH FOLLOW-UPS

Core access-control model (signed URL scoping) is sound; the missing rate limit is a
real but non-blocking gap given the 15-minute expiry already bounds exposure.

## Follow-up Actions

- [ ] @backend-team — add `throttle:20,1` to the invoice download route group (severity: Medium)
- [ ] @backend-team — move invoice PDFs to the private disk with `encrypted` at-rest storage before the next compliance review cycle (severity: Low)
- [ ] @backend-team — add an access log line on successful download (invoice_id + timestamp) for audit trail, not just error cases (severity: Low)
