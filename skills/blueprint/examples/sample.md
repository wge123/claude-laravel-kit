# Plan: Add rate limiting to the /api/export endpoint

**Slug**: `rate-limit-export-endpoint`
**Created**: 2026-07-14
**Status**: Reviewed
**Mode**: Branch/PR (`git` + `gh` detected)
**Base branch**: `main`

## Objective

`POST /api/export` is unthrottled and a single client can trigger enough
concurrent exports to starve the worker pool. Done = the endpoint returns
`429` with a `Retry-After` header once a client exceeds 5 requests/minute,
and existing export tests still pass.

## Pre-flight findings

- **Git**: clean
- **GitHub CLI**: authenticated as `willem`
- **Default branch**: `main`
- **Relevant existing plans/memory**: none found

## Dependency graph

```mermaid
graph LR
  S01 --> S02
```

## Parallel groups

| Group | Steps | Can start after |
|-------|-------|------------------|
| A | S01 | immediately |
| serial | S02 | S01 |

## Steps

## Step 1 — Add a token-bucket rate limiter middleware

**ID**: S01
**Depends on**: none — can start immediately
**Blocks**: [S02]
**Parallel group**: A
**Model tier**: strongest
**Branch/PR**: `feature/rate-limit-export-endpoint-step-1` → PR against `main`

### Context brief

- **Relevant files**: `src/middleware/` (new file `rate-limit.ts` goes
  here), `src/lib/redis.ts` (existing Redis client — reuse it, don't add a
  second connection)
- **Decisions already made**: none — this step makes the design call
- **Constraints**: must not add a new runtime dependency; the codebase
  already has `ioredis` for session storage, use it for the token bucket
  too (see dependency ladder — reuse before adding)
- **Non-goals**: this step does not wire the middleware into any route —
  that's Step 2. It only builds and unit-tests the limiter in isolation.

### Tasks

- [ ] Write `src/middleware/rate-limit.ts`: a factory
      `rateLimit({ windowSeconds, max })` returning Express middleware,
      backed by a Redis `INCR` + `EXPIRE` token bucket keyed on client IP
- [ ] Unit tests in `src/middleware/rate-limit.test.ts` covering: under
      limit passes through, at limit returns 429 with `Retry-After`, bucket
      resets after the window

### Verification

```bash
npm test -- rate-limit
```

Pass = all cases in `rate-limit.test.ts` green, no other suite affected.

### Exit criteria

- [ ] `rate-limit.test.ts` passes with 3/3 cases green
- [ ] `rateLimit()` is exported from `src/middleware/index.ts`

### Rollback

Revert the PR — the middleware isn't wired into any route yet, so no
runtime behavior changes until Step 2 lands.

---

## Step 2 — Apply the limiter to /api/export

**ID**: S02
**Depends on**: [S01]
**Blocks**: none — terminal
**Parallel group**: serial
**Model tier**: default
**Branch/PR**: `feature/rate-limit-export-endpoint-step-2` → PR against `main`

### Context brief

- **Relevant files**: `src/routes/export.ts` (the route handler),
  `src/middleware/rate-limit.ts` (built in Step 1 — import it, don't
  re-implement)
- **Decisions already made**: token bucket + Redis approach and the
  `rateLimit({ windowSeconds, max })` signature were decided in Step 1 —
  call it with `{ windowSeconds: 60, max: 5 }` per the Objective
- **Constraints**: existing `export.test.ts` integration tests must still
  pass unmodified (they don't currently hit the limit, so no test data
  changes needed)
- **Non-goals**: this step does not add rate limiting to any other route

### Tasks

- [ ] Import `rateLimit` in `src/routes/export.ts` and apply it to the
      `POST /api/export` handler with `{ windowSeconds: 60, max: 5 }`
- [ ] Add one integration test asserting the 6th request within a minute
      returns 429

### Verification

```bash
npm test -- export
```

Pass = full `export.test.ts` suite green, including the new 429 case.

### Exit criteria

- [ ] `export.test.ts` passes with the new 429 case included
- [ ] Manual `curl` loop (6x `POST /api/export`) shows request 6 returning
      429 with a `Retry-After` header

### Rollback

Revert the PR — removing the middleware call restores the unthrottled
handler; the limiter itself (Step 1) stays in place unused.

## Review record

- **Reviewer model**: opus
- **Findings**: none critical. One nit fixed inline before Register: Step 2
  originally didn't specify the `max`/`windowSeconds` values, which would
  have forced the executing agent to re-derive them from the Objective —
  added explicitly to the Context brief per the anti-pattern catalog's
  "context brief references another step" check.
- **Anti-patterns checked**: pass — no oversized steps, no circular deps,
  no vague exit criteria, rollback present on both steps.

## Change log

| Date | Mutation | Step(s) | Reason |
|------|----------|---------|--------|
| — | — | — | no mutations after registration |
