# Laravel Verification — Reference

Deeper detail for each phase in SKILL.md: tool choice, failure modes, and edge cases.
Read this when a phase fails and the fix isn't obvious from the command output, or when
deciding which optional tool/flag variant applies to a given project.

## Static analysis: choosing and reading PHPStan / Larastan / Psalm

| Tool | Config file | Levels | Laravel-aware? |
|---|---|---|---|
| PHPStan | `phpstan.neon` / `phpstan.neon.dist` | `0` (loose) – `9` (strictest) | Only with `larastan/larastan` extension (`includes: [vendor/larastan/larastan/extension.neon]`) |
| Larastan | same as PHPStan (it's a PHPStan extension) | same 0-9 scale | Yes — understands facades, Eloquent magic methods, container bindings |
| Psalm | `psalm.xml` | `1` (strictest) – `8` (loosest) — inverted vs PHPStan | Needs `psalm/plugin-laravel` for facade/model awareness |

- A project using bare PHPStan without Larastan will throw false positives on `Model::query()`
  chains, facade static calls, and `$request->validated()` shapes — check `composer.json` for
  `larastan/larastan` before treating those as real bugs.
- Level jumps are rarely worth doing mid-project as a verification-time fix; if the configured
  level is failing on pre-existing code, that's a signal for a separate cleanup task, not
  something to patch during a verification pass.
- Psalm's numeric levels are the reverse of PHPStan's — level 1 is strictest. Don't compare the
  numbers directly across tools when reading a project's config.

## Pint

- Config: `pint.json` (absent = Laravel preset defaults). Presets: `laravel` (default), `psr12`,
  `symfony`.
- `vendor/bin/pint --test` — dry run, exit 1 if anything would change, makes no edits (what
  verification uses).
- `vendor/bin/pint` (no `--test`) — auto-fixes in place. Only appropriate outside the
  verification loop (e.g. as a pre-commit step), never silently during a verification run.
- `vendor/bin/pint --dirty` — only lints files with uncommitted git changes; useful for a fast
  local pre-PR check but not a substitute for the full `--test` run in CI.

## Tests and coverage

- `php artisan test` wraps PHPUnit/Pest; failures print the assertion diff — read the first
  failure fully before assuming later failures are related (one broken factory/seeder often
  cascades into many unrelated-looking failures).
- `--coverage` requires Xdebug or PCOV. `XDEBUG_MODE=coverage` is the Xdebug path; if the project
  uses PCOV instead, coverage works without setting `XDEBUG_MODE` at all — don't assume a missing
  coverage report means the flag was wrong before checking which extension is installed
  (`php -m | grep -Ei 'xdebug|pcov'`).
- `--parallel` (Pest/PHPUnit ParaTest) speeds up CI but can surface database state races that
  don't occur serially — a test that's flaky only under `--parallel` usually means two tests
  share database state that should be isolated (missing `RefreshDatabase`/`DatabaseTransactions`,
  or a hardcoded ID/slug both tests use).
- Coverage threshold: this skill doesn't hardcode a number — read the project's CI config
  (`--min=`) or `laravel-tdd` skill guidance if one isn't set. Report the actual percentage in
  the verification report regardless.

## `composer audit`

- Exit code 0 = no known advisories. Exit code non-zero = at least one advisory found; the
  command itself doesn't distinguish severity in its exit code, so read the printed table.
- Severity in output: `critical` / `high` / `medium` / `low`. A `low` advisory with no available
  patched version is a legitimate **Caveat / Accepted Risk** in the report — not an automatic
  block — but say so explicitly and name the package.
- To suppress a specific advisory once it's been triaged and accepted, add it to
  `"audit": {"ignore": ["CVE-XXXX-XXXXX"]}` in `composer.json`. Verification should flag any
  ignored advisory that's been sitting for a long time (no fixed date tracked) as worth
  revisiting, not silently treat the suppression as resolved.
- `composer audit` only checks Composer (PHP) dependencies. It says nothing about `npm audit` /
  frontend deps — if the project has a `package.json` with a build step, that's a separate check
  outside this skill's scope unless asked to extend it.

## Migrations

- `php artisan migrate --pretend` prints the SQL that *would* run — it does not execute
  data-dependent logic inside a migration (e.g. a migration that reads existing rows to backfill
  a column). Those migrations need a staging dry-run against a real data copy, not just
  `--pretend`, before they're truly verified.
- `migrate:status` shows Ran/Pending per migration — a `Pending` migration in a branch about to
  merge is expected; a `Pending` migration already on `main`/`master` is a red flag (someone
  merged a migration without running it, or the target env is stale).
- Filename convention: `Y_m_d_His_verb_noun.php` (e.g. `2025_03_14_154210_add_status_to_orders_table.php`).
  Out-of-order timestamps (a new migration dated earlier than one already merged) will run in the
  wrong order relative to teammates' local databases — flag this even though `migrate:status`
  won't catch it.
- `down()` review: a migration with an empty or missing `down()` is irreversible by definition —
  that's not automatically a failure, but the report should call it out explicitly so a human
  decides whether that's acceptable (e.g. destructive `DROP COLUMN` migrations are often
  intentionally one-way, which is fine if flagged).
- CI test databases: `RefreshDatabase` (transaction rollback per test, fast) vs `migrate:fresh`
  (drops and rebuilds, slower but catches migration-order bugs that transactions hide). If tests
  pass with `RefreshDatabase` but the project has migration-order concerns, consider recommending
  a `migrate:fresh --seed` run as a supplementary check, not a replacement.

## Build / deploy readiness

- `config:cache` freezes `config/*.php` at build time — any code calling `env()` **outside**
  `config/` files (in a controller, a service, a Blade view) returns `null` after caching. This
  is the single most common "worked locally, broke after deploy" bug in this phase; grep for
  `env(` outside `config/` and `.env*` if `config:cache` verification passes but something that
  reads `env()` at runtime looks wrong afterward.
- `route:cache` fails if any route uses a Closure instead of a controller reference — the error
  message names the offending route file/line.
- `view:cache` requires `storage/framework/views` to be writable; a failure here is almost always
  a permissions/ownership issue in the target environment, not a template bug.
- `optimize:clear` before the cache commands is important — stale cached config/routes from a
  previous deploy can mask whether the *current* code actually caches cleanly.
- Laravel Octane (if present): cached config/services can leak application state across requests
  inside the same worker. If the project runs Octane, note it in the report — the standard
  cache-warmup checks above are necessary but not sufficient; Octane-specific memory-leak checks
  are out of this skill's scope unless the project asks for them.

## Queue and scheduler

- `horizon:status` returns one of: `running`, `paused`, `inactive` (no supervisors registered).
  `inactive` on a project that's supposed to use Horizon in production is a deploy blocker, not
  a warning.
- `queue:monitor {queue} --max=N` only **warns** (fires the `QueueBusy` event) when backlog
  exceeds `N` — it does not fail the command or change its exit code. Don't treat a clean exit
  from `queue:monitor` as proof the queue is healthy; read its output.
- Queue driver matters for what these commands even mean: on the `sync` driver there is no real
  queue (jobs run inline), so `queue:failed` / `horizon:status` are meaningless — verify the
  configured `QUEUE_CONNECTION` before spending time on this phase.
- The active healthcheck dispatch (SKILL.md Phase 7) must never run against a production queue
  connection — confirm the environment before running `queue:work --once`, since a misconfigured
  connection string could point "staging" at prod Redis.

## CI environment differences

- GitHub Actions / GitLab CI typically need explicit `mysql`/`redis`/`postgres` service
  containers matching production's engine — a project using SQLite in-memory for speed in CI but
  MySQL in production can pass every phase here and still break on a MySQL-specific query (raw
  SQL, `JSON_CONTAINS`, collation-sensitive comparisons) that only surfaces in production.
- If `.env.ci` or `.env.testing` differs meaningfully from `.env.example`, note the delta when it
  affects a phase's result (e.g. `APP_DEBUG=true` in `.env.testing` is normal and not a Phase 1
  finding; the same value in a staging `.env` is).

## Exit code quick reference

| Command | Exit 0 means | Non-zero typically means |
|---|---|---|
| `vendor/bin/pint --test` | already formatted | files would change — run without `--test` to fix, then re-verify |
| `vendor/bin/phpstan analyse` | no errors at configured level | errors listed in output; read file:line, don't just re-run |
| `php artisan test` | all tests passed | at least one failure/error — read the first failure fully |
| `composer audit` | no known advisories | one or more advisories — read severity before deciding it blocks |
| `composer validate` | `composer.json`/`composer.lock` in sync and valid | schema error, or lock file out of sync with json (run `composer update --lock`) |
