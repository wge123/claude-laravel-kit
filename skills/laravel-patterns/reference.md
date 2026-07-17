# Laravel Patterns — Reference

Deeper material pulled out of SKILL.md so the workflow core stays lean. Read
this when you need a decision (which layer does this logic belong in?) or when
you hit one of the documented edge cases below.

## Controller vs Service vs Action vs Job

| Situation | Put logic in |
|---|---|
| Single use case, one entry point, no branching orchestration | **Action** (`handle()` only) |
| Coordinates 2+ actions/repositories, or shared across multiple controllers | **Service** |
| Pure HTTP concerns: request → DTO → call → response shape | **Controller** (nothing else) |
| Work that can be slow, retried, or doesn't need to block the response | **Job** (queued) |
| Reacting to something that already happened (side effect, not the primary write) | **Event listener**, not inline in the Action |

Anti-pattern: a Service that only wraps a single Action's `handle()` call with no
added logic — delete the Service, call the Action directly.

## Migrations — naming and pitfalls

- Filename: `YYYY_MM_DD_HHMMSS_verb_table_description.php` (e.g.
  `2026_07_14_093000_create_orders_table.php`). Timestamps must be strictly
  increasing in commit order — two migrations with the same minute created by
  parallel branches will merge out of order; bump the seconds by hand if needed.
- `down()` must be a real inverse. `Schema::dropIfExists()` for `create`
  migrations; explicit `dropColumn`/`renameColumn` reversal for `table()`
  migrations. A `down()` that does nothing silently breaks rollback in CI.
- Foreign keys: always pick delete behavior explicitly
  (`cascadeOnDelete()`, `restrictOnDelete()`, `nullOnDelete()`). The Laravel
  default (`RESTRICT`, DB-dependent) surfaces as a confusing 500 in production
  if left implicit and a parent row gets deleted.
- Adding a NOT NULL column to a table with existing rows needs a
  `->default(...)` or a two-step migration (add nullable → backfill → add
  constraint) — a bare NOT NULL add fails on non-empty tables.
- Renaming a column that's referenced by a raw SQL query, view, or another
  service's read replica breaks silently until that path runs — grep for the
  old column name across the repo before renaming.

## Query Objects and Global Scopes

- Global scopes are for filters that should apply *everywhere by default*
  (e.g. multi-tenant `WHERE account_id = ?`, soft-delete filtering). Anything
  narrower belongs in a named scope (`scopeActive`), not a global scope —
  global scopes are easy to forget about and hard to spot in a stack trace.
- If a model has a global scope, tests that need the excluded rows must call
  `withoutGlobalScope()` or `withoutGlobalScopes()` explicitly — a common
  source of "why is this query returning nothing in tests" confusion.
- Query Objects (immutable builder wrappers, see SKILL.md) are worth the
  ceremony only when a filter combination is reused across 3+ call sites with
  different subsets of filters. For a single call site, chain scopes directly.

## Events, Jobs, and Queues

- Prefer a named queue connection per class of work
  (`emails`, `exports`, `webhooks`) over dumping everything on `default` — it
  lets you scale/pause workers independently and keeps a slow export from
  starving password-reset emails.
- Set `$tries` and `backoff()` explicitly on jobs that call external services;
  the Laravel default (1 try, no backoff) means a transient network blip fails
  the whole job with no retry.
- Handlers must be idempotent when `$tries > 1` — a job that partially
  completed before a timeout will run again from the start. Guard with a
  unique constraint, a status column check, or `ShouldBeUnique`.
- `ShouldQueue` events: listener failures are silent unless you configure
  `failed()` on the listener or watch `queue:failed`. Don't assume "no
  exception in the log" means the listener ran.
- Prefer domain Events for things other code should react to (order paid →
  send receipt, update analytics). Don't use events as a control-flow
  mechanism for the primary write path itself — that belongs in the Action.

## Caching

- Cache tags require a tag-capable store (Redis, Memcached, DynamoDB, Array).
  `file` and `database` cache drivers throw on `Cache::tags(...)` — check
  `CACHE_STORE` before writing tag-based invalidation.
- Invalidate on model events via an Observer (`created`/`updated`/`deleted`),
  not inline in every place that writes the model — a second write path added
  later will forget the inline `Cache::forget()` and serve stale data.
- Cache keys that embed a user/tenant id must also embed anything that
  changes the query result shape (locale, feature flag state) or two users
  will read each other's cached response.
- Set a TTL even on "rarely changes" data. An unbounded cache entry survives a
  bad deploy that wrote wrong data into it; a TTL gives you a self-healing
  upper bound.

## Configuration and environments

- After `config:cache`, calls to `env()` outside `config/*.php` return `null`
  in production — `env()` must only appear inside config files, and code
  should read via `config('services.foo.key')`, never `env('FOO_KEY')`
  directly in application code.
- Config files must not contain closures or non-serializable values — 
  `config:cache` will fail to build (or worse, silently skip) if it does.
- Keep per-environment overrides in `.env`, not in branches of `config/*.php`
  keyed on `app()->environment()` — that pattern breaks `config:cache` because
  the environment check freezes at cache-build time.

## Mass assignment and over-exposure

- `$fillable` should list every column the form request can set — if
  `rules()` accepts a field `$fillable` doesn't list, the write silently
  no-ops instead of erroring, which is a confusing bug to chase down.
- Never use `$guarded = []` on a model reachable from a form request; it
  disables mass-assignment protection entirely and any unexpected input key
  (e.g. `is_admin`) gets written.
- API Resources should whitelist fields explicitly (`return ['id' => ...,
  ...]`), never spread `$this->resource->toArray()` — that leaks every
  column, including ones added later that were never meant to be public.

## Common failure modes checklist

| Symptom | Likely cause |
|---|---|
| Query count grows with row count in a list endpoint | Missing `->with([...])` — N+1 on a relation accessed in a loop/resource |
| Test passes locally, fails in CI with "no rows found" | Global scope filtering out fixture data; missing `withoutGlobalScope()` |
| Config value is `null` in production only | `env()` called outside `config/*.php` after `config:cache` |
| Queued job runs twice, causes duplicate side effect | Handler not idempotent, `$tries > 1` retried after partial completion |
| Route model binding 404s on a valid id | Wrong binding key, or `scopeBindings()` parent/child mismatch |
| Cache returns another tenant's data | Cache key missing tenant/user discriminator |
| Migration rollback (`down()`) errors or no-ops | `down()` not written as a true inverse of `up()` |
