# Worked Example: reviewing `plans/redis-session-store.md`

Single-file mode. The blueprint adds a Redis-backed session store to a
TypeScript/Express API (`package.json` present, no `composer.json` —
web-stack experts don't apply). This is the chat-output report the
skill produces, following `template.md` Variant 1, followed by the
one-line footnote it leaves in the blueprint file itself.

---

```markdown
# Blueprint Review: redis-session-store

## Summary

| Severity | Count | Experts |
|----------|-------|---------|
| CRITICAL | 1 | security-reviewer |
| HIGH     | 2 | typescript-reviewer, security-reviewer |
| MEDIUM   | 1 | architect |

## Experts Dispatched

- [x] typescript-reviewer — plan is entirely TypeScript/Express, primary expert (opus)
- [x] security-reviewer — plan introduces session storage, a security-sensitive surface (sonnet)
- [x] architect — general cross-cutting pass, always included (sonnet)
- [ ] database-reviewer — skipped: Redis usage here is pure key-value session storage, no schema/query surface

## CRITICAL Findings

### [C1] Session secret falls back to a hardcoded default (Step 1 — found by: security-reviewer)
Step 1's code snippet initializes the session middleware with
`secret: process.env.SESSION_SECRET || 'dev-secret'`. If the env var is
unset in production — a realistic deploy misconfiguration, not an edge
case — every session is signed with a secret checked into git history.
Must fail closed: throw at startup if `SESSION_SECRET` is unset instead
of silently falling back.

## HIGH Findings

### [H1] No TTL set on the Redis session key (Step 1 — found by: typescript-reviewer)
The `RedisStore` config in Step 1 doesn't pass a `ttl` option, so
session keys never expire in Redis even after the cookie expires
client-side — unbounded memory growth in the store over time.

### [H2] Session ID not regenerated on login (Step 2 — found by: security-reviewer)
Step 2's login handler reuses the pre-auth session ID after
authenticating the user instead of calling `req.session.regenerate()`.
This is a session-fixation vector: an attacker who fixes a victim's
pre-auth session ID inherits their authenticated session.

## MEDIUM Findings

### [M1] Step 1 and Step 2 both edit `src/app.ts` (Step 1, Step 2 — found by: architect)
Not a conflict (different sections of the file) but worth a Review
note so the implementer doesn't assume the steps are independent when
sequencing PRs.

## Cross-Expert Conflicts

None.

## Architecture Review

Dependency graph is correct (Step 2 depends on Step 1's middleware
existing). No missing steps. Rollback on Step 2 is underspecified —
"revert the PR" doesn't account for sessions already regenerated
in-flight — flagged as M1's sibling concern but left as a Review note
rather than a fix, since resolving it properly means adding rollback
detail, which is structural, not surgical.

## Recommendation

- [x] **Ready to execute** — all CRITICAL/HIGH issues fixed, blueprint updated
- [ ] **Fix first**
- [ ] **Redesign needed**

## Fixes Applied

- C1 — fixed inline: snippet now throws at startup if `SESSION_SECRET` is unset
- H1 — fixed inline: added `ttl: 60 * 60 * 24` (24h) to the `RedisStore` config, matching the cookie's existing `maxAge`
- H2 — fixed inline: login handler now calls `req.session.regenerate()` before setting `req.session.userId`
- M1 — added `**Review note (M1):** Steps 1 and 2 both touch src/app.ts — sequence their PRs, don't run in parallel.` to Step 2's Context brief
```

---

After presenting the report above, the skill edits
`plans/redis-session-store.md` directly (Edit tool, not a rewrite) and
appends this footnote, replacing any prior one:

```markdown
---
_Reviewed by /blueprint-review on 2026-07-14 (typescript-reviewer, security-reviewer, architect) — 1 CRITICAL, 2 HIGH, 1 MEDIUM applied. See chat report for details._
```

Note what does **not** appear in the file: no Summary table, no
per-finding write-ups, no Cross-Expert Conflicts section. Those live
only in the chat report above — the blueprint file gets the one-liner
and the actual code/task edits.
