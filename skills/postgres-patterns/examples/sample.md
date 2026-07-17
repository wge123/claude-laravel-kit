# Example: orders table with pagination and RLS

Worked example following the [template](../template.md) — a per-user `orders` table for a
storefront, listed newest-first with cursor pagination.

## 1. Purpose

Orders placed by users; the app's primary access pattern is "this user's orders, newest first,
paginated" plus an admin queue that claims pending orders for fulfillment.

## 2. Table Definition

```sql
CREATE TABLE orders (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id bigint NOT NULL REFERENCES users (id),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'shipped', 'cancelled')),
  total numeric(10,2) NOT NULL CHECK (total >= 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
```

`bigint` id, `text` for status (not `varchar`), `numeric(10,2)` for money (not `float`),
`timestamptz` throughout.

## 3. Indexes

| Query | Index type | Statement |
|---|---|---|
| `WHERE user_id = ? ORDER BY id DESC` (cursor pagination) | Composite, equality + range | `CREATE INDEX idx_orders_user_id_id ON orders (user_id, id DESC);` |
| `WHERE status = 'pending' ORDER BY created_at` (fulfillment queue) | Partial, equality + range | `CREATE INDEX idx_orders_pending ON orders (created_at) WHERE status = 'pending';` |

Foreign key `user_id` is covered by the first index, so no separate unindexed-FK finding from
`scripts/detect-antipatterns.sql`.

## 4. Row Level Security

```sql
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;

CREATE POLICY orders_select_own ON orders
  FOR SELECT
  USING ((SELECT auth.uid()) = user_id);

CREATE POLICY orders_insert_own ON orders
  FOR INSERT
  WITH CHECK ((SELECT auth.uid()) = user_id);
```

`auth.uid()` wrapped in `SELECT` so the planner evaluates it once per query, not once per row.

## 5. Access Patterns / Queries

```sql
-- Cursor-paginated order history for a user
SELECT id, status, total, created_at
FROM orders
WHERE user_id = $1 AND id < $last_id
ORDER BY id DESC
LIMIT 20;

-- Fulfillment worker claims the next pending order
UPDATE orders SET status = 'processing'
WHERE id = (
  SELECT id FROM orders WHERE status = 'pending'
  ORDER BY created_at LIMIT 1
  FOR UPDATE SKIP LOCKED
) RETURNING *;
```

## 6. Migration Notes

New table, no existing traffic to protect — plain `CREATE INDEX` is fine (no `CONCURRENTLY`
needed). No backfill. Requires the `users` table to exist first (FK dependency).

## 7. Verification

- `scripts/detect-antipatterns.sql`: no unindexed FKs, no bloat (new table).
- `scripts/validate.sh` against this file: clean — no `varchar`, no bare `timestamp`, no `float`
  near money columns, no `OFFSET`, `auth.uid()` correctly wrapped.
- `EXPLAIN (ANALYZE, BUFFERS)` on the pagination query shows `Index Scan using idx_orders_user_id_id`, no `Seq Scan`.
