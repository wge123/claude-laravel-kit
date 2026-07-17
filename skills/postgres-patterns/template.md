<!--
Schema Design Worksheet — fill-in skeleton for the artifact this skill actually produces:
a new table (or a migration touching one), designed against the patterns in SKILL.md.

How to use: copy this file's structure into your answer (or into the migration file itself
as a header comment), replace every <!-- --> placeholder, then delete the placeholders you
filled. Keep the SQL blocks — they're the working draft, not decoration.
-->

# Schema Design Worksheet: <!-- table or feature name, e.g. "orders" -->

## 1. Purpose
<!-- One sentence: what does this table store, and what's the PRIMARY access pattern?
     e.g. "orders placed by users; looked up by user_id, paginated by created_at" -->

## 2. Table Definition

```sql
CREATE TABLE <!-- table_name --> (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  <!-- column_name --> <!-- type --> <!-- NOT NULL / DEFAULT / CHECK -->,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
```

<!-- Walk every column against the Data Type Quick Reference in SKILL.md:
     - IDs: bigint, not int or random uuid
     - Strings: text, not varchar(n)
     - Timestamps: timestamptz, not timestamp
     - Money: numeric(p,s), not float
     - Flags: boolean, not varchar/int
     Note any deliberate deviation and why (e.g. "varchar(2) for ISO country code — fixed width is the point"). -->

## 3. Indexes

<!-- List every query this table must serve, then pick an index type from the Index Cheat Sheet. -->

| Query (WHERE / JOIN / ORDER BY) | Index type | Statement |
|---|---|---|
| <!-- e.g. WHERE status = 'pending' AND created_at > ? --> | <!-- composite --> | `CREATE INDEX ...` |

<!-- Check: does every foreign key have a supporting index? (scripts/detect-antipatterns.sql catches misses.) -->

## 4. Row Level Security

<!-- Does this table need RLS? If the answer is no, say why (internal-only table, service-role-only access, etc.)
     and skip the block below. If yes: -->

```sql
ALTER TABLE <!-- table_name --> ENABLE ROW LEVEL SECURITY;

CREATE POLICY <!-- policy_name --> ON <!-- table_name -->
  FOR <!-- SELECT/INSERT/UPDATE/DELETE/ALL -->
  USING ((SELECT auth.uid()) = <!-- owning column -->);  -- auth.uid() wrapped in SELECT — see reference.md
```

## 5. Access Patterns / Queries

<!-- The real queries the application will run. Prefer cursor pagination over OFFSET,
     FOR UPDATE SKIP LOCKED for queue-style claims, ON CONFLICT for upserts. Paste the
     actual statements here, not just descriptions. -->

## 6. Migration Notes

<!-- - New table, or altering one already carrying production data/traffic?
     - If altering: does the index need CREATE INDEX CONCURRENTLY? Any backfill required?
       (See the database-migrations skill for zero-downtime sequencing.)
     - Any config/extension prerequisite (e.g. pg_stat_statements, pgcrypto)? -->

## 7. Verification

<!-- - Ran scripts/detect-antipatterns.sql after creating? Any hits?
     - Ran scripts/validate.sh against this file? Any warnings, and are they justified?
     - EXPLAIN (ANALYZE, BUFFERS) run on the hot query — index actually used? -->
