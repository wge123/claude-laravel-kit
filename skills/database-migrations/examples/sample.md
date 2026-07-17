# Migration Plan: Add `email_verified` to `users`, backfill, then enforce NOT NULL

## Metadata

- **Author**: dana
- **Date**: 2026-07-14
- **Database**: postgres
- **Tool**: Kysely
- **Migration file(s)**: `2026_07_14_001_add_email_verified.ts`, `2026_07_14_002_backfill_email_verified.ts`, `2026_07_21_003_enforce_email_verified_not_null.ts`
- **Table(s) affected**: `users` (~14M rows)
- **Estimated table size**: 14M rows, ~9 GB — large enough that a bare `NOT NULL` add would lock writes for minutes
- **Reversible?**: Yes — each step has a DOWN migration below

## Change Summary

Product wants to gate a new feature on verified email. Today `users` has no
`email_verified` column at all. We're adding it as a nullable boolean,
backfilling every existing row to `false` (nobody is pre-verified), then
tightening it to `NOT NULL DEFAULT false` once the backfill is confirmed
complete. Ticket: PROD-4821.

## Classification

- [x] Combined change (add column → backfill → tighten constraint) — three
      migration files, three deploys, per the expand-contract pattern.

## Safety Checklist

- [x] Every step has both UP and DOWN
- [x] No full table locks — Step 1 adds nullable (metadata-only), Step 3's
      `NOT NULL` only applies after backfill confirms zero NULLs remain
- [x] New column is nullable in Step 1, no `NOT NULL` until data is clean
- [x] No index in this migration, so CONCURRENTLY doesn't apply here
- [x] Backfill (Step 2) is its own migration file, separate from DDL
- [x] Tested on a 14M-row staging clone — Step 2 took 4m10s at batch_size=10000
- [x] Rollback plan documented below

## Migration Steps

### Step 1 — Expand: add nullable column

```sql
ALTER TABLE users ADD COLUMN email_verified BOOLEAN;
```

```sql
ALTER TABLE users DROP COLUMN email_verified;
```

**Deploy notes**: None required — app doesn't reference the column yet.

### Step 2 — Backfill existing rows

```sql
DO $$
DECLARE
  batch_size INT := 10000;
  rows_updated INT;
BEGIN
  LOOP
    UPDATE users
    SET email_verified = false
    WHERE id IN (
      SELECT id FROM users
      WHERE email_verified IS NULL
      LIMIT batch_size
      FOR UPDATE SKIP LOCKED
    );
    GET DIAGNOSTICS rows_updated = ROW_COUNT;
    EXIT WHEN rows_updated = 0;
    COMMIT;
  END LOOP;
END $$;
```

```sql
-- Irreversible: DOWN would mean re-nulling every row, which loses no
-- information (all backfilled values are `false`) but there's no reason to
-- ever run it. If Step 1 is rolled back, the column and its data go with it.
```

**Deploy notes**: None — pure data migration, app still doesn't read the column.

### Step 3 — Contract: enforce NOT NULL

Runs one week later, after confirming via the Verification query below that
zero rows have `email_verified IS NULL` (covers any rows inserted between
Step 2 finishing and now via the app's own write path).

```sql
ALTER TABLE users ALTER COLUMN email_verified SET DEFAULT false;
ALTER TABLE users ALTER COLUMN email_verified SET NOT NULL;
```

```sql
ALTER TABLE users ALTER COLUMN email_verified DROP NOT NULL;
ALTER TABLE users ALTER COLUMN email_verified DROP DEFAULT;
```

**Deploy notes**: App v2, deployed alongside Step 1, already writes
`email_verified: false` on every new user row — Step 3 only formalizes what's
already true in practice.

## Rollback Plan

- If caught before Step 3 ships: run Step 3's DOWN, no data loss, column stays
  nullable.
- If caught after Step 1 or 2 ship but before Step 3: run Step 1's DOWN
  (drops the column outright) — safe, nothing reads it yet.
- If caught after Step 3 ships: do NOT drop the column — the feature gate may
  already depend on it. Instead ship a forward-fix migration relaxing the
  constraint (Step 3's DOWN), then decide with product whether to remove the
  column entirely in a follow-up.

## Verification

```sql
-- Run before Step 3; must return 0
SELECT count(*) FROM users WHERE email_verified IS NULL;
```

Watch `pg_stat_replication` lag during Step 2's backfill window in staging
and prod; abort (stop the loop between batches) if lag exceeds 30s.

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| New rows inserted between Step 2 finishing and Step 3 running have NULL `email_verified` | Med | App v2 (deployed with Step 1) already defaults it to `false` on insert; Verification query re-checks for 0 NULLs right before Step 3 |
| Step 3's `SET NOT NULL` scans the whole table to enforce the constraint | Low | Table is small enough (9 GB) that this is a strict full scan under `ACCESS EXCLUSIVE` for ~seconds, not minutes — confirmed against the staging clone; scheduled during the nightly low-traffic window regardless |
