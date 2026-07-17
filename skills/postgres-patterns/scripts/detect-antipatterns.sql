-- detect-antipatterns.sql
-- Runnable diagnostics for common PostgreSQL anti-patterns.
-- Run each query independently (e.g. `psql -f detect-antipatterns.sql` or copy/paste one block at a time).

-- ============================================================
-- 1. Unindexed foreign keys
-- Foreign keys without a supporting index cause slow deletes/updates
-- on the referenced table (full scan of the child table for each check).
-- ============================================================
SELECT conrelid::regclass, a.attname
FROM pg_constraint c
JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = ANY(c.conkey)
WHERE c.contype = 'f'
  AND NOT EXISTS (
    SELECT 1 FROM pg_index i
    WHERE i.indrelid = c.conrelid AND a.attnum = ANY(i.indkey)
  );

-- ============================================================
-- 2. Slow queries
-- Requires the pg_stat_statements extension (CREATE EXTENSION IF NOT EXISTS pg_stat_statements;).
-- Surfaces queries averaging over 100ms, worst first.
-- ============================================================
SELECT query, mean_exec_time, calls
FROM pg_stat_statements
WHERE mean_exec_time > 100
ORDER BY mean_exec_time DESC;

-- ============================================================
-- 3. Table bloat
-- Dead tuples accumulate when autovacuum can't keep up; high counts
-- degrade both scan performance and index efficiency.
-- ============================================================
SELECT relname, n_dead_tup, last_vacuum
FROM pg_stat_user_tables
WHERE n_dead_tup > 1000
ORDER BY n_dead_tup DESC;
