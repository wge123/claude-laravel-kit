---
name: database-migrations
description: Database migration best practices for schema changes, data migrations, rollbacks, and zero-downtime deployments across PostgreSQL, MySQL, and common ORMs (Prisma, Drizzle, Kysely, Django, golang-migrate). Use when creating or reviewing schema migrations, altering tables, writing data backfills, or planning zero-downtime deploys.
origin: ECC
---

# Database Migration Patterns

Safe, reversible database schema changes for production systems.

## When to Activate

- Creating or altering database tables
- Adding/removing columns or indexes
- Running data migrations (backfill, transform)
- Planning zero-downtime schema changes
- Setting up migration tooling for a new project

## Core Principles

1. **Every change is a migration** — never alter production databases manually
2. **Migrations are forward-only in production** — rollbacks use new forward migrations
3. **Schema and data migrations are separate** — never mix DDL and DML in one migration
4. **Test migrations against production-sized data** — a migration that works on 100 rows may lock on 10M
5. **Migrations are immutable once deployed** — never edit a migration that has run in production

## Migration Safety Checklist

Before applying any migration:

- [ ] Migration has both UP and DOWN (or is explicitly marked irreversible)
- [ ] No full table locks on large tables (use concurrent operations)
- [ ] New columns have defaults or are nullable (never add NOT NULL without default)
- [ ] Indexes created concurrently (not inline with CREATE TABLE for existing tables)
- [ ] Data backfill is a separate migration from schema change
- [ ] Tested against a copy of production data
- [ ] Rollback plan documented

For anything beyond a trivial additive change, write this checklist up as a
full migration plan — see Bundled Resources below.

## Zero-Downtime Migration Strategy

For critical production changes, follow the expand-contract pattern:

```
Phase 1: EXPAND
  - Add new column/table (nullable or with default)
  - Deploy: app writes to BOTH old and new
  - Backfill existing data

Phase 2: MIGRATE
  - Deploy: app reads from NEW, writes to BOTH
  - Verify data consistency

Phase 3: CONTRACT
  - Deploy: app only uses NEW
  - Drop old column/table in separate migration
```

Each phase is its own migration file and its own deploy — never collapse
them. See `reference.md`'s Zero-Downtime Timeline Example for a dated
walkthrough.

## Anti-Patterns

| Anti-Pattern | Why It Fails | Better Approach |
|-------------|-------------|-----------------|
| Manual SQL in production | No audit trail, unrepeatable | Always use migration files |
| Editing deployed migrations | Causes drift between environments | Create new migration instead |
| NOT NULL without default | Locks table, rewrites all rows | Add nullable, backfill, then add constraint |
| Inline index on large table | Blocks writes during build | CREATE INDEX CONCURRENTLY |
| Schema + data in one migration | Hard to rollback, long transactions | Separate migrations |
| Dropping column before removing code | Application errors on missing column | Remove code first, drop column next deploy |

## Bundled Resources

- **`template.md`** — fill-in skeleton for a Migration Plan doc. Use it for
  any non-trivial migration (large table, NOT NULL, rename, drop, backfill,
  or anything needing more than one deploy phase). Skip the ceremony for a
  simple nullable-column add.
- **`reference.md`** — tool-specific workflows and full code for PostgreSQL,
  MySQL, Prisma, Drizzle, Kysely, Django, and golang-migrate; a Postgres lock
  mode decision table (which operations block reads/writes); and a failure
  modes & recovery table (invalid concurrent index, dirty golang-migrate
  state, Django migration conflicts, etc). Read the section for your
  stack/situation — it's not meant to be read start to finish.
- **`examples/sample.md`** — one complete, filled-out migration plan
  (add-backfill-enforce NOT NULL on a 14M-row table) showing what
  `template.md` looks like in practice.
- **`scripts/validate.sh`** — run against a filled-out plan
  (`scripts/validate.sh path/to/plan.md`) to check required sections are
  present and the Safety Checklist is fully addressed. Pass migration files
  as extra args to also get a heuristic anti-pattern scan (missing DEFAULT,
  non-concurrent index, FK without NOT VALID).
