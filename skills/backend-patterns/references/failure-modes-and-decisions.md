# Failure Modes & Pattern Selection

Depth that doesn't fit in SKILL.md's worked examples: when to reach for each
pattern versus skip it, and how each one actually breaks in production. Read
this when a pattern from SKILL.md is misbehaving, or before committing to one
for a new feature. For caching/queues/logging, see
`references/operational-patterns.md` instead.

## Pattern selection

| Situation | Use | Skip |
|---|---|---|
| Single resource, one data source, no tests mocking data access | Direct query in the service/route | Repository interface (rung 1 — nothing will ever swap the implementation) |
| Multiple call sites need the same reads, or you unit-test business logic against a fake | Repository pattern | — |
| Business logic is literally "call repo, return result" with no branching | Nothing (call repo from route) | Service layer — an empty pass-through layer is pure indirection |
| Business logic combines >1 data source, enforces invariants, or has retries/side effects | Service layer | — |
| Relational queries with joins across many tables, or migrations-as-code | ORM (Prisma/Drizzle) — see `postgres-patterns` and `database-migrations` skills | Hand-rolled query builder |
| Two+ writes must succeed or fail together, same database | Postgres RPC / transaction client (below) | Sequential awaited calls with no rollback |
| Two+ writes span different services/databases | Saga / outbox pattern (out of scope here — this skill's transaction pattern only covers single-database atomicity) | A DB transaction — it cannot span services |

## Repository / Service layer

- **Leaky abstraction**: if the repository interface grows Supabase-specific
  types (`PostgrestError`, `SupabaseClient`) in its public signature, callers
  are coupled to Supabase anyway — the interface bought nothing. Keep the
  interface in plain domain types; translate errors inside the implementation.
- **God repository**: a repository whose interface has 15+ methods is usually
  two resources glued together. Split before it grows further.

## Transactions

- The `rpc()` pattern in SKILL.md only works if the backing Postgres function
  is `SECURITY DEFINER`-scoped correctly and the exception actually aborts
  the transaction — a caught-and-swallowed exception inside the function
  body will **commit partial writes**. Always let errors propagate (`RAISE`)
  inside the function.
- Without an RPC, most JS clients need an explicit transaction-capable client
  (e.g. `client.query('BEGIN')` / `COMMIT` / `ROLLBACK` on a single held
  connection) — calling `.insert()` twice on a pooled client is **not** a
  transaction; a failure after the first insert leaves it committed.
- Transactions don't fix idempotency: retrying a whole transaction after a
  timeout (client saw no response, server actually committed) can double-write.
  Give mutating endpoints an idempotency key when they're retried by clients.

## Retry with backoff

- Never wrap a non-idempotent write (`POST` that creates a record, a payment
  charge) in blind retry — a timeout on a request that actually succeeded
  server-side becomes a duplicate. Only retry reads and idempotent writes
  (PUT with a stable key), or add an idempotency key first.
- Plain exponential backoff (`2^i * 1000`) with many concurrent callers
  retrying the same failure creates a thundering herd — all retries land on
  the same ~1s/2s/4s ticks. Add jitter: `delay * (0.5 + Math.random() * 0.5)`.
- Cap total retry time, not just attempt count — 3 retries with 1s/2s/4s
  backoff is fine; the same loop with a slow-failing upstream (each attempt
  takes 10s) is a 30s+ hang the caller didn't sign up for. Set an overall
  deadline.

## Rate limiting

- The in-memory `RateLimiter` in SKILL.md keeps state in one process's
  memory. It silently stops working the moment the app runs as more than one
  instance (horizontally scaled server) or as serverless functions (each
  invocation can be a cold process with an empty map) — every instance
  enforces the limit independently, so the *effective* limit is
  `maxRequests × instanceCount`, and it resets on every cold start. Use a
  shared store (Redis/Upstash sliding-window or token-bucket) for anything
  deployed serverless or behind a load balancer with >1 instance.
- `x-forwarded-for` is client-supplied unless you're behind a proxy that
  strips/overwrites it (Vercel, Cloudflare, your own nginx with
  `proxy_set_header`). If it isn't guaranteed trustworthy, an attacker can
  set an arbitrary value per request and get a fresh limit every time. Read
  the IP from whatever your platform guarantees as authoritative instead of
  trusting the header blindly.

## Auth & authorization

- JWT vs session cookie: JWT is stateless (no DB lookup to validate) but
  can't be revoked before expiry without a denylist — keep access-token
  lifetimes short (minutes) and use a refresh token (rotated, stored
  server-side/httpOnly) for long-lived sessions. A session cookie backed by
  a server-side store can be revoked instantly but costs a lookup per
  request (mitigate with a cache).
- The `rolePermissions` RBAC table in SKILL.md is flat — it answers "can a
  user with this role do X at all", not "can *this* user do X to *this*
  record". The moment you need "can edit own post but not others'", flat
  RBAC isn't enough; check resource ownership in the handler/service after
  the role check, don't try to encode it in the permissions table.
- `requirePermission` throwing `ApiError(403, ...)` after `requireAuth`
  already ran means unauthenticated requests correctly get 401 and
  authenticated-but-unauthorized requests get 403 — don't collapse these to
  a single status code; clients (and users debugging "why can't I log in")
  rely on the distinction.

## Query optimization

- Serverless functions opening a fresh Postgres connection per invocation
  exhaust the database's connection limit fast. Use a pooler (Supabase's
  pooler/pgbouncer in transaction mode) rather than raw connections when the
  runtime is serverless — this is a deployment concern the query code can't
  fix by itself.
- Offset pagination (`OFFSET n`) degrades linearly with `n` — page 500 scans
  and discards the first 500 pages of rows. Prefer cursor/keyset pagination
  (`WHERE id > :lastId ORDER BY id LIMIT n`) once a table is large; see the
  **api-design** skill for the pagination contract shape.
- N+1 is not always a literal `for` loop — `.map(async ...)` combined with
  `Promise.all` still issues N queries, it just parallelizes them. It's
  faster than sequential N+1 but still N round trips against a batch fetch's
  1. The fix is the same: collect IDs, batch-fetch, map back.
