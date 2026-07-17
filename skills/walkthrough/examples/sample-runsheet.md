<!--
Sample runsheet showing the per-unit format from walkthrough/SKILL.md Phase 2,
assembled end to end for a small generic example project: adding rate-limiting to
an API. This is a reference for shape and tone, not a real plan.
-->

# Runsheet: add-rate-limiting.plan.md

- **Source plan(s)**: `plans/add-rate-limiting.plan.md`
- **Date**: 2026-07-14
- **Git rev**: `a1b2c3d` (main)

## Units

### S01 — Add a token-bucket rate limiter middleware
- **files**: `src/middleware/rate-limit.ts` (new), `src/middleware/index.ts`
- **pre**: branch `feature/rate-limiting` checked out from `main`
- **do**: implement a token-bucket limiter (window: 60s, default limit: 100 req)
  as Express middleware; export it from `src/middleware/index.ts`
- **accept**: `npm test -- rate-limit.test.ts` — all cases pass, including the
  429-after-limit case
- **depends**: none   **parallel-group**: A   **size**: M
- **agent-ready**: yes

### S02 — Wire the limiter into the public API routes
- **files**: `src/routes/api/*.ts`
- **pre**: S01 merged (middleware exported and tested)
- **do**: apply `rateLimit()` to every route under `src/routes/api/`, reading the
  per-route limit from `src/config/rate-limits.ts` (existing file, no changes needed)
- **accept**: `curl -i localhost:3000/api/widgets` × 101 in a loop returns `429` on
  the 101st request with a `Retry-After` header
- **depends**: [S01]   **parallel-group**: B   **size**: S
- **agent-ready**: yes

### S03 — Persist rate-limit counters in Redis instead of in-memory
- **files**: `src/middleware/rate-limit.ts`, `src/lib/redis.ts`
- **pre**: S01 merged
- **do**: swap the in-memory token bucket for a Redis-backed one so limits survive
  process restarts and are shared across instances
- **accept**: two API processes pointed at the same Redis instance share one rate
  limit budget (verified by hitting either process and observing the combined count)
- **depends**: [S01]   **parallel-group**: B   **size**: M
- **agent-ready**: no — `BLOCKED(D1)`: which Redis client/connection pattern to use
  is undecided (see Decisions needed)

### S04 — Provision the shared Redis instance in the staging environment
- **files**: n/a — infrastructure, not repo files
- **pre**: S03 resolved and merged
- **do**: create the staging Redis instance in the cloud provider console, note its
  connection string, and add it to the staging secrets manager as `REDIS_URL`
- **accept**: `redis-cli -u $REDIS_URL PING` returns `PONG` from a staging shell
- **depends**: [S03]   **parallel-group**: serial   **size**: S
- **agent-ready**: no (manual) — requires cloud provider console access and
  credentials an agent should not hold

## Decisions needed

| ID | Decision | Blocks | Status |
|----|----------|--------|--------|
| D1 | Redis client library/connection pattern for the rate limiter (`ioredis` singleton vs. per-request connection vs. existing `src/lib/redis.ts` wrapper) | S03 | deferred — needs a look at `src/lib/redis.ts`'s existing pooling before deciding |

## Walkthrough log

| file:line | what | resolution |
|-----------|------|------------|
| `plans/add-rate-limiting.plan.md:12` | Plan originally said "add rate limiting to all routes" — ambiguous on public vs internal routes | corrected: scoped to `src/routes/api/` (public) only; internal routes are trusted service-to-service calls |
| `plans/add-rate-limiting.plan.md:28` | Plan assumed in-memory counters were sufficient | corrected: multi-instance staging deploy means counters must be shared — added S03/S04 |
| `plans/add-rate-limiting.plan.md:31` | Which Redis client to use was unstated | deferred as D1 — needs a read of `src/lib/redis.ts` before deciding |
