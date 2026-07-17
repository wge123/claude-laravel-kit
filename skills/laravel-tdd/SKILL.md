---
name: laravel-tdd
description: Test-driven development for Laravel with PHPUnit and Pest, factories, database testing, fakes, and coverage targets.
origin: ECC
---

# Laravel TDD Workflow

Test-driven development for Laravel applications using PHPUnit and Pest with 80%+ coverage (unit + feature).

For the RED/GREEN checkpoint ritual (git checkpoint commits per TDD stage), see the `tdd-workflow` skill — it isn't repeated here.

## When to Use

- New features or endpoints in Laravel
- Bug fixes or refactors
- Testing Eloquent models, policies, jobs, and notifications
- Prefer Pest for new tests unless the project already standardizes on PHPUnit

## How It Works

### Red-Green-Refactor Cycle

1) Write a failing test
2) Implement the minimal change to pass
3) Refactor while keeping tests green

### Test Layers

- **Unit**: pure PHP classes, value objects, services
- **Feature**: HTTP endpoints, auth, validation, policies
- **Integration**: database + queue + external boundaries

Choose layers based on scope:

- Use **Unit** tests for pure business logic and services.
- Use **Feature** tests for HTTP, auth, validation, and response shape.
- Use **Integration** tests when validating DB/queues/external services together.

### Database Strategy

- `RefreshDatabase` for most feature/integration tests (runs migrations once per test run, then wraps each test in a transaction when supported; in-memory databases may re-migrate per test)
- `DatabaseTransactions` when the schema is already migrated and you only need per-test rollback
- `DatabaseMigrations` when you need a full migrate/fresh for every test and can afford the cost

Use `RefreshDatabase` as the default for tests that touch the database: for databases with transaction support, it runs migrations once per test run (via a static flag) and wraps each test in a transaction; for `:memory:` SQLite or connections without transactions, it migrates before each test. Use `DatabaseTransactions` when the schema is already migrated and you only need per-test rollbacks.

### Testing Framework Choice

- Default to **Pest** for new tests when available.
- Use **PHPUnit** only if the project already standardizes on it or requires PHPUnit-specific tooling.

### Factories and States

- Use factories for test data
- Define states for edge cases (archived, admin, trial)

```php
$user = User::factory()->state(['role' => 'admin'])->create();
```

### Quick Example (Pest)

```php
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;

use function Pest\Laravel\actingAs;
use function Pest\Laravel\assertDatabaseHas;

uses(RefreshDatabase::class);

test('owner can create project', function () {
    $user = User::factory()->create();

    $response = actingAs($user)->postJson('/api/projects', [
        'name' => 'New Project',
    ]);

    $response->assertCreated();
    assertDatabaseHas('projects', ['name' => 'New Project']);
});
```

For the full pattern library (fakes, Sanctum auth, policy/Gate tests, Inertia assertions,
coverage/CI, test config, decision tables, and failure modes) see `reference.md`.

## Bundled Resources

- **`template.md`** — fill-in skeleton for the artifact this skill produces: a test file
  (Pest primary, PHPUnit variant included), with slots and a pre-done checklist. Start
  here when writing a new test.
- **`reference.md`** — deeper pattern library: fakes for every side-effect facade, Sanctum
  auth, policy/Gate tests, Inertia assertions, the database-trait decision table, coverage/CI
  setup, and an edge-case/failure-mode table (flaky tests, hollow coverage, N+1 regressions).
  Read the section you need, not top-to-bottom.
- **`examples/sample.md`** — one complete worked example of a full red-green-refactor
  cycle (failing test → minimal implementation → refactor pass) for a realistic feature.
- **`scripts/validate.sh <path-to-test-file.php>`** — deterministic shape check on a
  finished test file: naming convention, correct `tests/` subdirectory, at least one test
  definition and assertion, DB trait present when factories/DB assertions are used, and
  flakiness smells (`sleep()`, unfaked `now()`). Run it before considering a test file done.
