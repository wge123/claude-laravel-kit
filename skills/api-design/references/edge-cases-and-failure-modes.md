# Edge Cases and Failure Modes

Depth that doesn't fit in SKILL.md's core workflow: situations that come up
once an API has been live for a while, not on day one. Read this when a
design review surfaces one of these scenarios, not as a first pass.

## Idempotency for Non-Idempotent Methods

POST is not idempotent by default — a retried request (client timeout, flaky
network) can create a duplicate resource. For POST endpoints where duplicate
creation is a real risk (payments, orders, anything with side effects):

```
POST /api/v1/orders
Idempotency-Key: 7d3f9c2a-... (client-generated UUID)
```

Server behavior:
- First request with a given key: process normally, store `(key → response)`.
- Repeat request with the same key: return the stored response without
  reprocessing, same status code.
- Keys expire after a window (24h is typical) — don't store forever.
- Scope keys per-client (e.g. per API key), not globally, so two different
  clients can reuse the same UUID by coincidence without colliding.

## Optimistic Concurrency Control

Two clients PUT/PATCH the same resource concurrently — last write silently
wins and one client's change is lost. Use conditional requests:

```
GET /api/v1/documents/abc-123
→ ETag: "33a64df5"

PUT /api/v1/documents/abc-123
If-Match: "33a64df5"
```

If the current ETag doesn't match, return `412 Precondition Failed` instead
of applying the write. Cheaper alternative: a `version` integer field in the
resource body, checked server-side on write, incremented on success.

## Long-Running / Async Operations

An operation that can't complete within a normal request timeout (bulk
export, video processing, ML inference) shouldn't block the HTTP response.

```
POST /api/v1/exports
→ 202 Accepted
  Location: /api/v1/exports/job-abc-123

GET /api/v1/exports/job-abc-123
→ 200 OK
  { "data": { "status": "processing", "progress": 0.4 } }
  # or "status": "completed", "result_url": "..."
  # or "status": "failed", "error": {...}
```

Don't use `202` for things that just happen to be slow — reserve it for
genuinely decoupled processing. If polling interval matters, tell clients via
a `Retry-After` header on the `202` response.

## Batch / Bulk Operations

A single endpoint accepting an array of operations needs its own error model
— an all-or-nothing failure loses which items succeeded.

```json
POST /api/v1/orders/batch
{ "items": [ { "sku": "A" }, { "sku": "B" } ] }
```

```json
HTTP/1.1 207 Multi-Status
{
  "data": [
    { "status": 201, "data": { "id": "abc" } },
    { "status": 422, "error": { "code": "out_of_stock", "field": "sku" } }
  ]
}
```

Decide and document up front: does one item failing abort the whole batch
(transactional) or do independent items succeed/fail independently
(best-effort, per-item status as above)? Best-effort is far more common for
public APIs because it doesn't force clients to retry the whole batch for one
bad item.

## PATCH Semantics: Null vs Absent

PATCH is a partial update, but "partial" is ambiguous for nullable fields:

- Field **absent** from the request body → don't touch it.
- Field **present with value `null`** → clear it.

This only works if the request body is parsed as "has key" vs "key missing",
not as a struct with zero-valued defaults (a common bug in typed languages —
a Go struct field left unset and a field explicitly sent as `null` are
indistinguishable unless you use pointers or a wrapper type). If the stack
can't make this distinction cheaply, document that PATCH treats missing and
null the same, or use `PUT` (full replacement) instead and avoid the
ambiguity entirely.

## Deep Pagination and Live Data

Offset pagination page 500 of a feed that's still receiving inserts will
skip or repeat rows relative to what the client already saw (see SKILL.md >
Pagination). Two mitigations short of a full cursor migration:

- Sort by an immutable, monotonic column (`id` or `created_at` with a
  tiebreaker) rather than a mutable one (`updated_at`, `popularity_score`) —
  at least the drift is bounded to genuinely new/changed rows.
- Cap `page` / `offset` at a sane maximum (e.g. 10,000 rows deep) and return
  `400` past it, forcing large consumers onto cursor pagination or a bulk
  export endpoint instead of deep-paging a live table.

## Webhooks (Outbound Notifications)

When the API needs to push events to clients instead of clients polling:

- **Envelope**: include an event id (for the idempotency case below), a
  type, a timestamp, and the resource payload — not just the raw resource.
  ```json
  { "id": "evt_123", "type": "order.cancelled", "created_at": "...", "data": {...} }
  ```
- **Retries**: webhooks will fail delivery (receiver down, timeout). Retry
  with exponential backoff, cap total attempts, and give clients a way to
  replay missed events (a `GET /events?since=` endpoint is the usual escape
  hatch).
- **Idempotency on the receiving end**: the same event may be delivered more
  than once — the `id` field lets receivers dedupe.
- **Signing**: sign the payload (HMAC over the raw body with a shared
  secret) so receivers can verify authenticity; put the signature in a
  header (`X-Signature`), never in the body.

## Soft Delete vs Hard Delete

`DELETE /api/v1/orders/:id` returning `204` doesn't specify whether the row
is gone or flagged. This matters for API consumers because it changes what
`GET` on the same id should do afterward:

| Delete type | GET after DELETE | Use when |
|---|---|---|
| Hard delete | `404 Not Found` | No audit/recovery need, or legally required erasure (GDPR) |
| Soft delete | `200 OK` with a `deleted_at` field, or `404` if the API hides soft-deleted rows by default | Recovery/audit trail needed |

Whichever is chosen, document it in the endpoint's error-cases table — it's
a common integration surprise otherwise.

## Rate Limiting Algorithms

SKILL.md covers the headers and tiers; the algorithm behind "requests
remaining" affects burst behavior:

| Algorithm | Behavior | Trade-off |
|---|---|---|
| Fixed window | Counter resets at a clock boundary (e.g. top of the minute) | Simple; allows 2x burst at window edges |
| Sliding window log | Tracks timestamps of recent requests | Accurate; more memory per client |
| Token bucket | Bucket refills at a steady rate, requests consume tokens | Smooths bursts; standard choice for public APIs |

Token bucket is the default recommendation unless there's a specific reason
to need exact request timestamps.

## Breaking vs Non-Breaking Change — Ambiguous Cases

SKILL.md's versioning list covers the clear cases. Two that trip people up:

- **Adding a required field to a request body** — breaking. Existing
  clients don't send it and now get `422`. Add as optional with a sane
  default, or bump the version.
- **Making an enum stricter** (previously any string accepted, now
  validated against a fixed list) — breaking for any client sending a value
  outside the new list, even though the field itself didn't change shape.
- **Reordering fields in a JSON response** — non-breaking for
  spec-compliant JSON clients (object key order isn't meaningful), but
  breaking in practice for clients that parse by position (CSV exports,
  some codegen'd strongly-ordered structs) — flag it in release notes even
  though it's not a version bump.
