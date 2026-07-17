<!-- Worked example of the api-design skill's output. Filled from template.md. -->

# API Design: Order Cancellation

Lets a customer or support agent cancel an order that hasn't shipped yet, and
lists a customer's orders with status filtering for the account dashboard.

## Endpoints

| Method | Path | Description |
|--------|------|-------------|
| GET    | /api/v1/orders | List the current user's orders |
| POST   | /api/v1/orders/:id/cancel | Cancel an order (non-CRUD action) |

## Resource Shape

```json
{
  "id": "ord_9f2a1c",
  "status": "pending",
  "total_cents": 4899,
  "currency": "USD",
  "created_at": "2026-07-10T14:02:00Z",
  "cancelled_at": null
}
```

## Request

### Path / Query Parameters

| Name | In | Type | Required | Description |
|------|----|------|----------|-------------|
| id | path | string | yes | Order id (POST /cancel only) |
| status | query | string | no | Filter by status: `pending`, `shipped`, `cancelled` |
| cursor | query | string | no | Opaque pagination cursor from a previous response |
| limit | query | integer | no | Page size, default 20, max 100 |

### Filtering / Sorting

```
GET /api/v1/orders?status=pending&limit=20
GET /api/v1/orders?cursor=eyJpZCI6Im9yZF85ZjJhMWMifQ&limit=20
```

### Body Schema (POST /cancel)

```typescript
// POST /api/v1/orders/:id/cancel
{
  reason: z.enum(["customer_request", "fraud_review", "out_of_stock"]).optional(),
}
```

## Response

### Success

```
HTTP/1.1 200 OK
```

```json
{
  "data": {
    "id": "ord_9f2a1c",
    "status": "cancelled",
    "cancelled_at": "2026-07-14T09:15:00Z"
  }
}
```

### Collection / Pagination

Pagination style: cursor — order history is a growing, frequently-inserted
list and the dashboard scrolls rather than jumps to a page number.

```json
{
  "data": [
    { "id": "ord_9f2a1c", "status": "pending", "total_cents": 4899 },
    { "id": "ord_7b3e02", "status": "pending", "total_cents": 1200 }
  ],
  "meta": {
    "has_next": true,
    "next_cursor": "eyJpZCI6Im9yZF83YjNlMDIifQ"
  }
}
```

### Error Cases

| Status | Error code | When it fires |
|--------|-----------|----------------|
| 401 | unauthorized | Missing or invalid bearer token |
| 403 | forbidden | Order belongs to a different user |
| 404 | not_found | Order id doesn't exist |
| 409 | already_cancelled | Order status is already `cancelled` |
| 422 | not_cancellable | Order status is `shipped` — past the cancellation window |

```json
{
  "error": {
    "code": "not_cancellable",
    "message": "Orders that have shipped cannot be cancelled."
  }
}
```

## Auth & Authorization

- Auth: Bearer token (`Authorization: Bearer <token>`)
- Access rule: user must own the order (`order.user_id == req.user.id`), or
  hold the `support_agent` role, which bypasses the ownership check but is
  still subject to the `not_cancellable` state rule.

## Rate Limiting

| Tier | Limit | Window |
|------|-------|--------|
| Authenticated | 100/min | Per user |

## Versioning Notes

- Breaking change? No — both are new endpoints under the existing `/api/v1`
  surface; no existing client behavior changes.
- If yes: n/a

## Checklist

- [x] Resource URL follows naming conventions (plural, kebab-case, no verbs — `/cancel` is a non-CRUD action, allowed sparingly per SKILL.md)
- [x] Correct HTTP method used (GET for list, POST for the cancel action)
- [x] Appropriate status codes returned (200, 401, 403, 404, 409, 422)
- [x] Input validated with schema (`reason` enum via Zod)
- [x] Error responses follow standard format with codes and messages
- [x] Pagination implemented for list endpoint (cursor)
- [x] Authentication required
- [x] Authorization checked (ownership + role bypass)
- [x] Rate limiting configured
- [x] Response does not leak internal details
- [x] Consistent naming with existing endpoints
- [ ] Documented (OpenAPI/Swagger spec updated) — pending, tracked separately
