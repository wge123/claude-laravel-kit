<!--
  Template: Migration Plan
  Fill this in before applying any non-trivial migration (new NOT NULL column,
  index on a large table, rename, drop, backfill, or anything that touches
  production data). Delete this comment block once filled in.

  For a small additive change (nullable column, no lock risk) you can skip
  the doc and just apply the migration — but still run the Safety Checklist
  mentally. This template is worth the ceremony once a table is large,
  the change is destructive, or more than one deploy phase is involved.
-->

# Migration Plan: <!-- short description, e.g. "Add email_verified to users" -->

## Metadata

- **Author**: <!-- who is running this -->
- **Date**: <!-- YYYY-MM-DD -->
- **Database**: <!-- postgres | mysql | other -->
- **Tool**: <!-- prisma | drizzle | kysely | django | golang-migrate | raw SQL -->
- **Migration file(s)**: <!-- filename(s) this plan produces, e.g. 20260714120000_add_email_verified.up.sql -->
- **Table(s) affected**: <!-- list every table touched -->
- **Estimated table size**: <!-- row count / disk size — this is what determines lock risk; "small" and "huge" need very different plans -->
- **Reversible?**: <!-- Yes — DOWN migration below undoes it cleanly | No — explain why (e.g. data loss on DROP COLUMN) -->

## Change Summary

<!-- One paragraph: what changes and why. Link the ticket/issue if there is one.
     A reviewer should understand the intent without reading the SQL. -->

## Classification

<!-- Check exactly one. This determines how many "Migration Steps" sections you need below.
     See SKILL.md Core Principles: schema and data migrations are never mixed in one file. -->

- [ ] Schema-only (DDL, no data movement)
- [ ] Data migration (backfill/transform, no schema change)
- [ ] Combined change (rename/remove/tighten a constraint) — requires the
      expand-contract phases below, each as its own migration file

## Safety Checklist

<!-- Straight from SKILL.md's Migration Safety Checklist. Every box must be
     checked, or the reason it doesn't apply noted inline, before this ships. -->

- [ ] Migration has both UP and DOWN, or is explicitly marked irreversible (see Metadata)
- [ ] No full table locks on large tables (concurrent/online operations used — see reference.md lock table)
- [ ] New columns are nullable or have a constant default (no bare `NOT NULL` added to an existing table)
- [ ] Indexes/constraints built concurrently or as `NOT VALID` + `VALIDATE`, not inline
- [ ] Data backfill is a separate migration file from the schema change
- [ ] Tested against a copy of production-sized data (not just dev fixtures)
- [ ] Rollback plan documented (see below) — not "we'll figure it out"

## Migration Steps

<!--
  One subsection per deploy phase. Simple additive change = one step, delete
  the rest. Rename/remove/tighten-constraint = use expand → migrate → contract,
  each shipped as its own migration + deploy, per SKILL.md's Zero-Downtime
  Migration Strategy. Delete unused steps.
-->

### Step 1 — <!-- e.g. "Expand: add new column" -->

```sql
<!-- UP: the forward SQL or ORM migration snippet for this step -->
```

```sql
<!-- DOWN: the exact statement(s) that undo this step, or write:
     "Irreversible: <reason>" if there truly is no safe way back -->
```

**Deploy notes**: <!-- app code changes that must ship in lockstep with this
step, if any (e.g. "app v2 must write to both columns starting here") -->

### Step 2 — <!-- e.g. "Backfill existing rows" -->

<!-- repeat the UP/DOWN/deploy-notes structure -->

### Step 3 — <!-- e.g. "Contract: drop old column" -->

<!-- repeat the UP/DOWN/deploy-notes structure -->

## Rollback Plan

<!-- If this needs to be undone after Step N has already run in production,
     what exactly happens? Name the concrete DOWN migration or forward-fix
     migration for each step that's already shipped. If a step is
     irreversible once applied (e.g. dropped column, deleted data), say so
     here explicitly and name the last safe rollback point. -->

## Verification

<!-- How you'll confirm the migration worked as intended:
     - query to spot-check row counts / sampled values post-backfill
     - dashboard/metric to watch during rollout (lock wait time, replication lag)
     - error budget or alert threshold that would trigger a rollback -->

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| <!-- e.g. "CREATE INDEX CONCURRENTLY blocks writes if run inside a transaction" --> | <!-- Low / Med / High --> | <!-- e.g. "run outside a transaction block; tool X requires --create-only for this" --> |
| <!-- e.g. "backfill runs long, bloats WAL" --> | <!-- --> | <!-- e.g. "batch_size=10000, run during low-traffic window, monitor replication lag" --> |
