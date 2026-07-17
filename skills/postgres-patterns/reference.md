# PostgreSQL Reference

Deeper material that doesn't fit SKILL.md's quick-reference format. Read a section when you
hit the situation it names — this isn't meant to be read front to back.

## Reading EXPLAIN (ANALYZE, BUFFERS) output

Always run with `ANALYZE, BUFFERS` (not bare `EXPLAIN`) when diagnosing — estimates alone hide
whether the planner was *right*.

| Signal | Read as |
|---|---|
| `Seq Scan` on a table with a filter | No usable index, or the planner decided the index wasn't selective enough. Check `rows` estimate vs actual. |
| `estimated rows` far from `actual rows` | Stale statistics — run `ANALYZE table_name`. Large gaps mislead the planner into bad join orders. |
| `Sort` with `Sort Method: external merge` | Sort spilled to disk — `work_mem` too low for this query, or an index could avoid the sort entirely (`ORDER BY` matching index order). |
| `Buffers: shared read` (not `hit`) | Physical disk read, not cache. High read counts on a repeated query mean the working set doesn't fit `shared_buffers`. |
| `Nested Loop` with large row counts on the inner side | Fine if inner side is index-backed and outer is small; a scan-heavy inner side means a hash or merge join would likely be faster — check if statistics or `work_mem` are steering the planner wrong. |
| `Index Scan` vs `Index Only Scan` | Index Only Scan avoids the heap fetch entirely (needs a covering index or all-visible pages). Prefer it for hot read paths. |

## Locking and deadlocks

Lock modes, weakest to strongest (each blocks only the modes below it that conflict):

| Mode | Acquired by | Blocks |
|---|---|---|
| `ACCESS SHARE` | plain `SELECT` | `ACCESS EXCLUSIVE` only |
| `ROW SHARE` | `SELECT ... FOR UPDATE/SHARE` | `EXCLUSIVE`, `ACCESS EXCLUSIVE` |
| `ROW EXCLUSIVE` | `INSERT`/`UPDATE`/`DELETE` | `SHARE` and stronger |
| `SHARE UPDATE EXCLUSIVE` | `VACUUM` (non-full), `CREATE INDEX CONCURRENTLY` | itself, and `SHARE` and stronger |
| `SHARE` | `CREATE INDEX` (non-concurrent) | `ROW EXCLUSIVE` and stronger |
| `EXCLUSIVE` | rare — explicit `LOCK ... IN EXCLUSIVE MODE` | everything but `ACCESS SHARE` |
| `ACCESS EXCLUSIVE` | `DROP TABLE`, `ALTER TABLE`, `TRUNCATE`, plain `VACUUM FULL` | everything |

Common deadlock causes: two transactions updating the same rows in different order (fix: always
touch rows in a consistent order — e.g. `ORDER BY id` before `UPDATE`), and a long-running
transaction holding a row lock while a schema migration (`ALTER TABLE`, needs `ACCESS EXCLUSIVE`)
queues behind it and blocks every subsequent query. `SKIP LOCKED` (see SKILL.md's queue pattern)
sidesteps queueing entirely for job-claim workloads; `NOWAIT` fails fast instead of queueing.

## Isolation levels

Postgres default is `READ COMMITTED`. Anomalies each level prevents:

| Level | Dirty read | Non-repeatable read | Phantom read | Serialization anomaly |
|---|---|---|---|---|
| `READ COMMITTED` (default) | prevented | possible | possible | possible |
| `REPEATABLE READ` | prevented | prevented | prevented* | possible |
| `SERIALIZABLE` | prevented | prevented | prevented | prevented |

*Postgres's `REPEATABLE READ` is actually snapshot isolation — phantoms are prevented in
practice, but write skew is not. Use `SERIALIZABLE` (and handle `40001` serialization-failure
retries in application code) when true correctness under concurrent writes matters — e.g.
transferring balances between two rows.

## Connection pooling (PgBouncer) modes

| Mode | Connection held for | Prepared statements | Use when |
|---|---|---|---|
| `session` | whole client session | work | client needs session state (advisory locks, `SET`, temp tables) |
| `transaction` | one transaction | break unless named/re-prepared per connection | default choice for stateless app servers — highest reuse |
| `statement` | one statement | break; also disallows multi-statement transactions | max reuse, rarely worth the restrictions |

`transaction` mode is the common production default. It breaks server-side prepared statement
caching (each transaction may land on a different backend), which is why ORMs that prepare
statements (e.g. some Prisma/asyncpg configs) need `PREPARE`-free mode or a `statement_cache_size
= 0` equivalent when pooling through PgBouncer in transaction mode.

## Partitioning

Consider partitioning past roughly 50-100M rows or when old data is routinely bulk-deleted
(partition drop is instant; `DELETE` is not).

- **Range** — time-series data (`created_at`), the most common case. Pairs with retention via `DROP TABLE partition`.
- **List** — discrete categories (tenant_id, region) with roughly even distribution.
- **Hash** — even distribution with no natural range/list key; mainly for write-throughput spreading.

Pitfalls: a `UNIQUE`/`PRIMARY KEY` constraint on a partitioned table must include the partition
key. Foreign keys *referencing* a partitioned table work; foreign keys *from* one require care
pre-PG12. Queries that don't filter on the partition key scan every partition (partition pruning
only helps when the key is in the `WHERE` clause).

## VACUUM / autovacuum tuning

Default `autovacuum_vacuum_scale_factor` (20%) means a 10M-row table waits for 2M dead tuples
before autovacuum fires — too coarse for hot, high-churn tables. Tighten per table:

```sql
ALTER TABLE hot_table SET (autovacuum_vacuum_scale_factor = 0.02, autovacuum_analyze_scale_factor = 0.01);
```

Symptoms of autovacuum falling behind: `n_dead_tup` climbing in `pg_stat_user_tables` (see
`scripts/detect-antipatterns.sql`), bloated indexes, and query plans drifting from stale
statistics. `VACUUM FULL` reclaims disk but takes `ACCESS EXCLUSIVE` — never run it on a live
table without a maintenance window; use `pg_repack` for online bloat removal instead.

## Index type decision table (beyond the SKILL.md cheat sheet)

| Type | Best for | Notes |
|---|---|---|
| B-tree | equality, range, sorting | default; handles the large majority of cases |
| GIN | jsonb containment, full-text (`tsvector`), arrays | slower to build/update, fast to query |
| GiST | geometric types, range types, exclusion constraints | supports `EXCLUDE USING gist (...)` for "no overlapping ranges" constraints |
| SP-GiST | non-balanced data — IP ranges, quad-tree-like data | niche; rarely the right first choice |
| BRIN | huge, naturally-ordered tables (time-series by insert order) | tiny index size, much weaker selectivity than B-tree — only wins at scale |
| Hash | equality-only lookups | rarely worth it over B-tree since B-tree supports equality too and is WAL-logged more completely |

When **not** to index: low-cardinality columns queried alone (e.g. a boolean `is_active` with no
other predicate) rarely benefit — a partial index scoped to the interesting subset
(`WHERE is_active`) usually beats indexing the whole column. Every index also costs write
throughput and disk; don't add one speculatively — add it for a query you can show in `EXPLAIN`.

## Common failure modes

- **Connection exhaustion** — app pool size × instance count exceeds `max_connections`. Fix at
  the pooler (PgBouncer transaction mode), not by raising `max_connections` past what
  `shared_buffers`/RAM can back.
- **Lock queue pileup** — one `ALTER TABLE` waiting on a long transaction blocks every later
  query on that table (see Locking above). Check `pg_locks` joined to `pg_stat_activity` for the
  blocking PID; consider `lock_timeout` on migrations so they fail fast instead of queueing
  behind production traffic.
- **N+1 from application code** — not a Postgres problem per se, but shows up here as a burst of
  near-identical single-row queries in `pg_stat_statements`. Fix in the app layer (eager load /
  batch), not by tuning Postgres.
- **OFFSET pagination degrading over time** — cost grows with page depth (`O(n)`), not just
  page size; a "load more" feature that feels fine at page 5 falls over at page 500. Use the
  cursor pattern in SKILL.md.
