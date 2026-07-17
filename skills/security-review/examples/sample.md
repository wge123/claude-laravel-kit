# Security Review — Team Avatar Upload Endpoint

**Reviewed by:** claude
**Date:** 2026-07-14
**Scope:** `POST /api/teams/[teamId]/avatar`, `uploadTeamAvatar` handler, `avatars` Supabase storage bucket + RLS policy (PR #211)
**Out of scope:** Team creation/membership flow (unchanged in this PR), image processing pipeline (reviewed separately in PR #198)

## Scope

New endpoint lets a logged-in team member upload an image to replace the team's
avatar. Touches file upload validation, authorization (must be a member of the team
being modified), and Supabase storage/RLS (public bucket, but writes should be
member-only).

## Findings

| Category | Status | Severity | Notes / Fix |
|---|---|---|---|
| Secrets Management | Pass | — | Supabase service role key used only server-side; client uses anon key. No secrets in this diff. |
| Input Validation | Fail | High | Size/type checks exist (`validateFileUpload`, 5MB max, jpeg/png/gif) but there's no re-check of the *actual* file bytes — only `file.type` (client-supplied MIME) and the extension are checked, both spoofable. **Fix**: sniff the real content type server-side (e.g. `file-type` package reading magic bytes) before accepting the upload. |
| SQL Injection Prevention | N/A | — | No raw SQL in this path; team lookup uses Supabase's query builder. |
| Authentication | Pass | — | Route wrapped in the shared `withAuth` middleware; returns 401 if no valid session. |
| Authorization | Fail | Critical | Handler checks `session.user` exists but never checks that `session.user` is a *member of* `teamId` — any authenticated user can overwrite any team's avatar by guessing/enumerating team IDs (IDOR, see reference.md). **Fix**: add `const membership = await db.teamMembers.findUnique({ where: { teamId, userId } }); if (!membership) return 403`. |
| XSS Prevention | N/A | — | Avatar is served as an image `src` URL, not rendered as HTML; SVG is excluded from allowed types, closing the main SVG-XSS vector. |
| CSRF Protection | Pass | — | Endpoint requires a bearer token (not cookie-only session), which isn't subject to classic CSRF (no ambient credential attached by the browser). |
| Rate Limiting | Fail | Medium | No throttle on the upload route. Combined with the missing ownership check above, this also enables rapid enumeration of valid team IDs via response-time/status differences. **Fix**: add a per-user rate limit (e.g. 10/hour) alongside the authorization fix. |
| Sensitive Data Exposure | Pass | — | Errors return a generic "Upload failed" message; detailed errors go to server logs only, no stack traces in the response. |
| Row Level Security (Supabase) | Fail | High | `avatars` bucket RLS policy allows `INSERT` for any `authenticated` role with no team-membership condition — this is the storage-layer twin of the Authorization finding above and must be fixed independently (the API check alone doesn't stop a direct Supabase client call). **Fix**: add a policy scoping `INSERT`/`UPDATE` to rows where the path prefix matches a team the requester belongs to. |
| Security Headers / CSP | Pass | — | Global `next.config.js` CSP applies to all routes; `img-src` already allows the Supabase storage domain. |
| CORS | N/A | — | Same-origin API route, no cross-origin fetch involved. |
| Dependency Security | Pass | — | No new dependencies added in this PR; `npm audit` clean. |
| Blockchain / Wallet Signatures | N/A | — | Not a web3 project. |

## Overall Verdict

**Verdict:** BLOCKED

The missing team-membership check (API-level Authorization *and* the matching
Supabase RLS policy) lets any authenticated user overwrite any other team's avatar —
both must be fixed before merge, not just one, since either alone is bypassable.

## Follow-up Actions

- [ ] @web-team — sniff real file content-type via magic bytes, not client-supplied MIME (severity: High, blocking)
- [ ] @web-team — add team-membership check in the API handler (severity: Critical, blocking)
- [ ] @web-team — add matching Supabase RLS policy scoping avatar writes to team members (severity: High, blocking)
- [ ] @web-team — add per-user rate limit to the upload route (severity: Medium)
