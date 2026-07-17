---
name: postgres-patterns
description: PostgreSQL database patterns for query optimization, schema design, indexing, and security. Based on Supabase best practices. Use when writing SQL, designing Postgres schemas/indexes, or diagnosing slow queries.
origin: ECC
---

# PostgreSQL Patterns

Quick reference for PostgreSQL best practices. For detailed guidance, use the `database-reviewer` agent.

## When to Activate

- Writing SQL queries or migrations
- Designing database schemas
- Troubleshooting slow queries
- Implementing Row Level Security
- Setting up connection pooling

## Quick Reference

### Index Cheat Sheet

| Query Pattern | Index Type | Example |
|--------------|------------|---------|
| `WHERE col = value` | B-tree (default) | `CREATE INDEX idx ON t (col)` |
| `WHERE col > value` | B-tree | `CREATE INDEX idx ON t (col)` |
| `WHERE a = x AND b > y` | Composite | `CREATE INDEX idx ON t (a, b)` |
| `WHERE jsonb @> '{}'` | GIN | `CREATE INDEX idx ON t USING gin (col)` |
| `WHERE tsv @@ query` | GIN | `CREATE INDEX idx ON t USING gin (col)` |
| Time-series ranges | BRIN | `CREATE INDEX idx ON t USING brin (col)` |

### Data Type Quick Reference

| Use Case | Correct Type | Avoid |
|----------|-------------|-------|
| IDs | `bigint` | `int`, random UUID |
| Strings | `text` | `varchar(255)` |
| Timestamps | `timestamptz` | `timestamp` |
| Money | `numeric(10,2)` | `float` |
| Flags | `boolean` | `varchar`, `int` |

### Common Patterns

**Composite Index Order:**
```sql
-- Equality columns first, then range columns
CREATE INDEX idx ON orders (status, created_at);
-- Works for: WHERE status = 'pending' AND created_at > '2024-01-01'
```

**Covering Index:**
```sql
CREATE INDEX idx ON users (email) INCLUDE (name, created_at);
-- Avoids table lookup for SELECT email, name, created_at
```

**Partial Index:**
```sql
CREATE INDEX idx ON users (email) WHERE deleted_at IS NULL;
-- Smaller index, only includes active users
```

**RLS Policy (Optimized):**
```sql
CREATE POLICY policy ON orders
  USING ((SELECT auth.uid()) = user_id);  -- Wrap in SELECT!
```

**UPSERT:**
```sql
INSERT INTO settings (user_id, key, value)
VALUES (123, 'theme', 'dark')
ON CONFLICT (user_id, key)
DO UPDATE SET value = EXCLUDED.value;
```

**Cursor Pagination:**
```sql
SELECT * FROM products WHERE id > $last_id ORDER BY id LIMIT 20;
-- O(1) vs OFFSET which is O(n)
```

**Queue Processing:**
```sql
UPDATE jobs SET status = 'processing'
WHERE id = (
  SELECT id FROM jobs WHERE status = 'pending'
  ORDER BY created_at LIMIT 1
  FOR UPDATE SKIP LOCKED
) RETURNING *;
```

### Anti-Pattern Detection

Run `scripts/detect-antipatterns.sql` — finds unindexed foreign keys, slow queries (via `pg_stat_statements`), and table bloat.

Run `scripts/validate.sh <file.sql|file.md>` — greps a schema/migration file (or a worksheet's fenced ```sql blocks, if given a `.md` file) for the anti-patterns above (varchar, bare timestamp, float money, int ids, OFFSET pagination, unwrapped `auth.uid()`) before you ship it.

### Configuration Template

```sql
-- Connection limits (adjust for RAM)
ALTER SYSTEM SET max_connections = 100;
ALTER SYSTEM SET work_mem = '8MB';

-- Timeouts
ALTER SYSTEM SET idle_in_transaction_session_timeout = '30s';
ALTER SYSTEM SET statement_timeout = '30s';

-- Monitoring
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- Security defaults
REVOKE ALL ON SCHEMA public FROM public;

SELECT pg_reload_conf();
```

## Bundled Resources

- `template.md` - fill-in worksheet for designing a new table/migration (definition, indexes, RLS, queries, verification). Use it whenever the task is "add/change a table" rather than a one-off query.
- `reference.md` - deeper material this file doesn't cover: reading `EXPLAIN ANALYZE`, lock modes and deadlocks, isolation levels, PgBouncer pooling modes, partitioning, autovacuum tuning, and the full index-type decision table. Read the relevant section when you hit that situation, not front to back.
- `examples/sample.md` - one complete worked example (orders table: definition, indexes, RLS, cursor-paginated query, verification) showing the worksheet filled in.
- `scripts/validate.sh` - see Anti-Pattern Detection above. Accepts `.sql` or `.md` (scans only fenced ```sql blocks in `.md`, so prose isn't flagged).

## Related

- Agent: `database-reviewer` - Full database review workflow
- Skill: `backend-patterns` - API and backend patterns
- Skill: `database-migrations` - CONCURRENTLY indexes, batch updates, and other migration patterns that build on this skill's schema/index guidance

---

*Based on Supabase Agent Skills (credit: Supabase team) (MIT License)*
