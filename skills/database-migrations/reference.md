# Database Migrations — Reference

Deep reference material for the `database-migrations` skill. SKILL.md holds the
workflow core (principles, checklist, when to use expand-contract); this file
holds tool-specific commands, full SQL patterns, decision tables, and failure
recovery. Read the section you need — this file is not meant to be read start
to finish.

## Contents

- [PostgreSQL Patterns](#postgresql-patterns) — safe DDL, concurrent indexes, batched backfills
- [MySQL Patterns](#mysql-patterns) — instant DDL, online schema change, batched backfills
- [Lock Mode Decision Table (Postgres)](#lock-mode-decision-table-postgres) — which operations block writes/reads
- [Prisma](#prisma-typescriptnodejs)
- [Drizzle](#drizzle-typescriptnodejs)
- [Kysely](#kysely-typescriptnodejs)
- [Django](#django-python)
- [golang-migrate](#golang-migrate-go)
- [Zero-Downtime Timeline Example](#zero-downtime-timeline-example)
- [Failure Modes & Recovery](#failure-modes--recovery)

---

## PostgreSQL Patterns

### Adding a Column Safely

```sql
-- GOOD: Nullable column, no lock
ALTER TABLE users ADD COLUMN avatar_url TEXT;

-- GOOD: Column with default (Postgres 11+ is instant, no rewrite)
ALTER TABLE users ADD COLUMN is_active BOOLEAN NOT NULL DEFAULT true;

-- BAD: NOT NULL without default on existing table (requires full rewrite)
ALTER TABLE users ADD COLUMN role TEXT NOT NULL;
-- This locks the table and rewrites every row
```

### Adding an Index Without Downtime

```sql
-- BAD: Blocks writes on large tables
CREATE INDEX idx_users_email ON users (email);

-- GOOD: Non-blocking, allows concurrent writes
CREATE INDEX CONCURRENTLY idx_users_email ON users (email);

-- Note: CONCURRENTLY cannot run inside a transaction block
-- Most migration tools need special handling for this
```

### Renaming a Column (Zero-Downtime)

Never rename directly in production. Use the expand-contract pattern:

```sql
-- Step 1: Add new column (migration 001)
ALTER TABLE users ADD COLUMN display_name TEXT;

-- Step 2: Backfill data (migration 002, data migration)
UPDATE users SET display_name = username WHERE display_name IS NULL;

-- Step 3: Update application code to read/write both columns
-- Deploy application changes

-- Step 4: Stop writing to old column, drop it (migration 003)
ALTER TABLE users DROP COLUMN username;
```

### Removing a Column Safely

```sql
-- Step 1: Remove all application references to the column
-- Step 2: Deploy application without the column reference
-- Step 3: Drop column in next migration
ALTER TABLE orders DROP COLUMN legacy_status;

-- For Django: use SeparateDatabaseAndState to remove from model
-- without generating DROP COLUMN (then drop in next migration)
```

### Adding a Foreign Key or CHECK Constraint Without Locking

A plain `ADD CONSTRAINT` validates every existing row while holding a lock
that blocks writes. Split it:

```sql
-- Step 1: Add the constraint NOT VALID — instant, only checks new/updated rows
ALTER TABLE orders ADD CONSTRAINT fk_orders_user
  FOREIGN KEY (user_id) REFERENCES users (id) NOT VALID;

-- Step 2 (separate migration/transaction): validate existing rows.
-- Takes SHARE UPDATE EXCLUSIVE, not ACCESS EXCLUSIVE — reads/writes proceed.
ALTER TABLE orders VALIDATE CONSTRAINT fk_orders_user;
```

### Large Data Migrations

```sql
-- BAD: Updates all rows in one transaction (locks table)
UPDATE users SET normalized_email = LOWER(email);

-- GOOD: Batch update with progress
DO $$
DECLARE
  batch_size INT := 10000;
  rows_updated INT;
BEGIN
  LOOP
    UPDATE users
    SET normalized_email = LOWER(email)
    WHERE id IN (
      SELECT id FROM users
      WHERE normalized_email IS NULL
      LIMIT batch_size
      FOR UPDATE SKIP LOCKED
    );
    GET DIAGNOSTICS rows_updated = ROW_COUNT;
    RAISE NOTICE 'Updated % rows', rows_updated;
    EXIT WHEN rows_updated = 0;
    COMMIT;
  END LOOP;
END $$;
```

---

## MySQL Patterns

MySQL's DDL locking behavior differs from Postgres's and is version- and
storage-engine-dependent (InnoDB assumed below, MySQL 8.0+).

### Adding a Column Safely

```sql
-- GOOD: MySQL 8.0 supports INSTANT ADD COLUMN for simple appends
-- (no default expression referencing volatile functions, not first-in-row change)
ALTER TABLE users ADD COLUMN avatar_url VARCHAR(255), ALGORITHM=INSTANT;

-- Adding NOT NULL with a constant default is also INSTANT in 8.0.12+
ALTER TABLE users ADD COLUMN is_active TINYINT(1) NOT NULL DEFAULT 1, ALGORITHM=INSTANT;

-- Force the check — fails fast instead of silently falling back to a table copy
ALTER TABLE users ADD COLUMN role VARCHAR(32) NOT NULL DEFAULT 'member', ALGORITHM=INSTANT, LOCK=NONE;
```

Older MySQL (5.7 and earlier) or operations that can't use INSTANT (changing
column type, adding to a table with a `FULLTEXT`/`SPATIAL` index, etc.) fall
back to `ALGORITHM=INPLACE` (rebuilds the table but allows concurrent DML) or
`ALGORITHM=COPY` (full table copy, blocks writes — avoid).

### Adding an Index Without Downtime

```sql
-- GOOD: INPLACE index builds don't block DML (still holds a brief metadata lock)
ALTER TABLE users ADD INDEX idx_users_email (email), ALGORITHM=INPLACE, LOCK=NONE;

-- For very large tables or when INPLACE isn't safe, use an online schema
-- change tool instead of raw ALTER TABLE:
--   gh-ost (GitHub)      — https://github.com/github/gh-ost
--   pt-online-schema-change (Percona Toolkit)
-- Both copy the table in the background via triggers/binlog and cut over
-- atomically, at the cost of needing double the disk space temporarily.
```

### Renaming / Removing Columns

Same expand-contract discipline as Postgres — MySQL has no advantage here.
Never `RENAME COLUMN` directly against a live application; add the new
column, dual-write, backfill, cut over, then drop the old column.

### Large Data Migrations

```sql
-- BAD: single UPDATE across the whole table, long-held row locks, huge binlog/redo
UPDATE users SET normalized_email = LOWER(email);

-- GOOD: batch by primary key range, commit between batches
-- (run in a loop from application code or a script, not a stored procedure —
-- easier to pause/resume/observe)
UPDATE users
SET normalized_email = LOWER(email)
WHERE id BETWEEN @start AND @start + 9999
  AND normalized_email IS NULL;
-- advance @start by 10000 and repeat until no rows match
```

---

## Lock Mode Decision Table (Postgres)

Use this to decide whether an operation is safe to run inline or needs
splitting. "Blocks reads" and "blocks writes" describe the lock's effect on
*other* sessions while the DDL runs.

| Operation | Lock taken | Blocks reads | Blocks writes | Notes |
|---|---|---|---|---|
| `ADD COLUMN` (nullable, no default) | `ACCESS EXCLUSIVE` | briefly | briefly | Metadata-only, near-instant even on huge tables |
| `ADD COLUMN ... DEFAULT <const>` (PG 11+) | `ACCESS EXCLUSIVE` | briefly | briefly | Default stored as metadata, no rewrite |
| `ADD COLUMN ... NOT NULL` (no default) | `ACCESS EXCLUSIVE` | yes | yes | Full table rewrite to enforce constraint |
| `ALTER COLUMN TYPE` | `ACCESS EXCLUSIVE` | yes | yes | Rewrites table unless the type change is binary-coercible |
| `CREATE INDEX` | `SHARE` | no | yes | Blocks INSERT/UPDATE/DELETE for the duration of the build |
| `CREATE INDEX CONCURRENTLY` | `SHARE UPDATE EXCLUSIVE` | no | no | Two table scans, can be canceled leaving an `INVALID` index (see Failure Modes) |
| `ADD CONSTRAINT ... FOREIGN KEY` | `ACCESS EXCLUSIVE` (target), `ROW SHARE` (source, briefly) | yes | yes | Validates all existing rows while holding the lock — split with `NOT VALID` + `VALIDATE CONSTRAINT` |
| `ADD CONSTRAINT ... NOT VALID` | `ACCESS EXCLUSIVE` | briefly | briefly | Instant — only enforced for new/updated rows until validated |
| `VALIDATE CONSTRAINT` | `SHARE UPDATE EXCLUSIVE` | no | no | Scans existing rows without blocking concurrent writes |
| `DROP COLUMN` | `ACCESS EXCLUSIVE` | briefly | briefly | Metadata-only (marks column dropped, data reclaimed later by VACUUM) |
| `RENAME COLUMN` / `RENAME TABLE` | `ACCESS EXCLUSIVE` | briefly | briefly | Fast, but breaks any code still using the old name mid-deploy — never do this live |

Rule of thumb: anything that says "briefly" is safe to run inline in a normal
migration. Anything that says "yes/yes" needs a maintenance window, an
off-peak deploy, or a rewrite into the `NOT VALID` / `CONCURRENTLY` /
expand-contract form above.

---

## Prisma (TypeScript/Node.js)

### Workflow

```bash
# Create migration from schema changes
npx prisma migrate dev --name add_user_avatar

# Apply pending migrations in production
npx prisma migrate deploy

# Reset database (dev only)
npx prisma migrate reset

# Generate client after schema changes
npx prisma generate
```

### Schema Example

```prisma
model User {
  id        String   @id @default(cuid())
  email     String   @unique
  name      String?
  avatarUrl String?  @map("avatar_url")
  createdAt DateTime @default(now()) @map("created_at")
  updatedAt DateTime @updatedAt @map("updated_at")
  orders    Order[]

  @@map("users")
  @@index([email])
}
```

### Custom SQL Migration

For operations Prisma cannot express (concurrent indexes, data backfills):

```bash
# Create empty migration, then edit the SQL manually
npx prisma migrate dev --create-only --name add_email_index
```

```sql
-- migrations/20240115_add_email_index/migration.sql
-- Prisma cannot generate CONCURRENTLY, so we write it manually
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_users_email ON users (email);
```

---

## Drizzle (TypeScript/Node.js)

### Workflow

```bash
# Generate migration from schema changes
npx drizzle-kit generate

# Apply migrations
npx drizzle-kit migrate

# Push schema directly (dev only, no migration file)
npx drizzle-kit push
```

### Schema Example

```typescript
import { pgTable, text, timestamp, uuid, boolean } from "drizzle-orm/pg-core";

export const users = pgTable("users", {
  id: uuid("id").primaryKey().defaultRandom(),
  email: text("email").notNull().unique(),
  name: text("name"),
  isActive: boolean("is_active").notNull().default(true),
  createdAt: timestamp("created_at").notNull().defaultNow(),
  updatedAt: timestamp("updated_at").notNull().defaultNow(),
});
```

---

## Kysely (TypeScript/Node.js)

### Workflow (kysely-ctl)

```bash
# Initialize config file (kysely.config.ts)
kysely init

# Create a new migration file
kysely migrate make add_user_avatar

# Apply all pending migrations
kysely migrate latest

# Rollback last migration
kysely migrate down

# Show migration status
kysely migrate list
```

### Migration File

```typescript
// migrations/2024_01_15_001_create_user_profile.ts
import { type Kysely, sql } from 'kysely'

// IMPORTANT: Always use Kysely<any>, not your typed DB interface.
// Migrations are frozen in time and must not depend on current schema types.
export async function up(db: Kysely<any>): Promise<void> {
  await db.schema
    .createTable('user_profile')
    .addColumn('id', 'serial', (col) => col.primaryKey())
    .addColumn('email', 'varchar(255)', (col) => col.notNull().unique())
    .addColumn('avatar_url', 'text')
    .addColumn('created_at', 'timestamp', (col) =>
      col.defaultTo(sql`now()`).notNull()
    )
    .execute()

  await db.schema
    .createIndex('idx_user_profile_avatar')
    .on('user_profile')
    .column('avatar_url')
    .execute()
}

export async function down(db: Kysely<any>): Promise<void> {
  await db.schema.dropTable('user_profile').execute()
}
```

### Programmatic Migrator

```typescript
import { Migrator, FileMigrationProvider } from 'kysely'
import { promises as fs } from 'fs'
import * as path from 'path'
// ESM only — CJS can use __dirname directly
import { fileURLToPath } from 'url'
const migrationFolder = path.join(
  path.dirname(fileURLToPath(import.meta.url)),
  './migrations',
)

// `db` is your Kysely<any> database instance
const migrator = new Migrator({
  db,
  provider: new FileMigrationProvider({
    fs,
    path,
    migrationFolder,
  }),
  // WARNING: Only enable in development. Disables timestamp-ordering
  // validation, which can cause schema drift between environments.
  // allowUnorderedMigrations: true,
})

const { error, results } = await migrator.migrateToLatest()

results?.forEach((it) => {
  if (it.status === 'Success') {
    console.log(`migration "${it.migrationName}" executed successfully`)
  } else if (it.status === 'Error') {
    console.error(`failed to execute migration "${it.migrationName}"`)
  }
})

if (error) {
  console.error('migration failed', error)
  process.exit(1)
}
```

---

## Django (Python)

### Workflow

```bash
# Generate migration from model changes
python manage.py makemigrations

# Apply migrations
python manage.py migrate

# Show migration status
python manage.py showmigrations

# Generate empty migration for custom SQL
python manage.py makemigrations --empty app_name -n description
```

### Data Migration

```python
from django.db import migrations

def backfill_display_names(apps, schema_editor):
    User = apps.get_model("accounts", "User")
    batch_size = 5000
    users = User.objects.filter(display_name="")
    while users.exists():
        batch = list(users[:batch_size])
        for user in batch:
            user.display_name = user.username
        User.objects.bulk_update(batch, ["display_name"], batch_size=batch_size)

def reverse_backfill(apps, schema_editor):
    pass  # Data migration, no reverse needed

class Migration(migrations.Migration):
    dependencies = [("accounts", "0015_add_display_name")]

    operations = [
        migrations.RunPython(backfill_display_names, reverse_backfill),
    ]
```

### SeparateDatabaseAndState

Remove a column from the Django model without dropping it from the database
immediately:

```python
class Migration(migrations.Migration):
    operations = [
        migrations.SeparateDatabaseAndState(
            state_operations=[
                migrations.RemoveField(model_name="user", name="legacy_field"),
            ],
            database_operations=[],  # Don't touch the DB yet
        ),
    ]
```

---

## golang-migrate (Go)

### Workflow

```bash
# Create migration pair
migrate create -ext sql -dir migrations -seq add_user_avatar

# Apply all pending migrations
migrate -path migrations -database "$DATABASE_URL" up

# Rollback last migration
migrate -path migrations -database "$DATABASE_URL" down 1

# Force version (fix dirty state)
migrate -path migrations -database "$DATABASE_URL" force VERSION
```

### Migration Files

```sql
-- migrations/000003_add_user_avatar.up.sql
ALTER TABLE users ADD COLUMN avatar_url TEXT;
CREATE INDEX CONCURRENTLY idx_users_avatar ON users (avatar_url) WHERE avatar_url IS NOT NULL;

-- migrations/000003_add_user_avatar.down.sql
DROP INDEX IF EXISTS idx_users_avatar;
ALTER TABLE users DROP COLUMN IF EXISTS avatar_url;
```

---

## Zero-Downtime Timeline Example

```
Day 1: Migration adds new_status column (nullable)
Day 1: Deploy app v2 — writes to both status and new_status
Day 2: Run backfill migration for existing rows
Day 3: Deploy app v3 — reads from new_status only
Day 7: Migration drops old status column
```

---

## Failure Modes & Recovery

| Failure | Symptom | Recovery |
|---|---|---|
| `CREATE INDEX CONCURRENTLY` canceled or crashes mid-build | Index exists but marked `INVALID` in `pg_index`; queries silently skip it | `DROP INDEX CONCURRENTLY idx_name;` then re-run the `CREATE INDEX CONCURRENTLY` — never leave an invalid index in place, it wastes space and fools nobody |
| golang-migrate left in "dirty" state (process killed mid-migration) | `migrate up` refuses to run: `Dirty database version N` | Manually verify what actually applied against the DB, then `migrate force <N>` to mark it clean at the correct version, then re-run `up` |
| Django `makemigrations` produces conflicting migration numbers from two branches | `InconsistentMigrationHistory` or two `0015_*` files after merge | `python manage.py makemigrations --merge` to generate a merge migration; review it before applying |
| Long-running batched backfill (Postgres) blocks autovacuum / bloats WAL | Table bloat, replication lag climbs during the backfill | Lower `batch_size`, add a short `pg_sleep` between batches, or run during low-traffic windows; monitor `pg_stat_replication` lag live |
| MySQL `ALGORITHM=INSTANT` silently falls back to `INPLACE`/`COPY` | Migration takes far longer than expected, locks writes | Always pass the explicit `ALGORITHM=` clause so an unsupported op fails fast instead of silently degrading to a full table copy |
| Prisma `migrate deploy` fails partway through a multi-statement migration | Some DDL applied, `_prisma_migrations` table shows it as failed | Prisma migrations are NOT wrapped in a transaction by default for operations that can't run in one (e.g. `CREATE INDEX CONCURRENTLY`) — manually fix the DB to match the intended end state, then `prisma migrate resolve --applied <name>` |
| Two engineers' migrations both target the "latest" schema version and race in CI/CD | One migration silently no-ops or errors on "already exists" | Migration tools order by filename/timestamp — rebase and regenerate the later migration against `main` before merging, don't just resolve the text conflict |
