# Laravel TDD Reference

Deeper material pulled out of SKILL.md so the workflow core stays lean. Read the section
you need; this file isn't meant to be read top-to-bottom.

## Database Trait Decision Table

| Trait | When | Cost | Notes |
|---|---|---|---|
| `RefreshDatabase` | Default for feature/integration tests that touch the DB | Migrates once per run (static flag) on transaction-capable connections; re-migrates per test on `:memory:` SQLite or connections without transaction support | Safest default — use unless you have a specific reason not to |
| `DatabaseTransactions` | Schema is already migrated (e.g. persistent test DB) and you only need per-test rollback | Cheapest — no migration, just a wrapped transaction | Do not use against `:memory:` SQLite — there's nothing to roll back to between runs if the connection resets |
| `DatabaseMigrations` | You need a genuine full migrate/fresh for every single test | Most expensive — full migration per test | Rare; reach for it only when tests must observe a truly pristine schema (e.g. testing the migrations themselves) |
| (none) | Pure Unit tests — value objects, services with no Eloquent/DB touch | Free | If a "unit" test needs a DB trait, it's probably a Feature or Integration test misfiled |

## Fakes for Side Effects — full list

```php
use Illuminate\Support\Facades\{Bus, Queue, Mail, Notification, Event, Http, Storage};

Bus::fake();                    // dispatch(new SomeJob())      → Bus::assertDispatched(SomeJob::class)
Queue::fake();                  // dispatch(new SomeJob())      → Queue::assertPushed(SomeJob::class)
Mail::fake();                   // Mail::to($u)->send(...)      → Mail::assertSent(InvoiceMail::class)
Notification::fake();           // $user->notify(...)           → Notification::assertSentTo($user, InvoiceReady::class)
Event::fake();                  // event(new OrderPlaced(...))  → Event::assertDispatched(OrderPlaced::class)
Http::fake();                   // outbound Http::get/post      → Http::assertSent(fn ($req) => $req->url() === '...')
Storage::fake('s3');            // file uploads                → Storage::disk('s3')->assertExists($path)
```

Fake at the narrowest scope that isolates the boundary — faking `Http` doesn't require
also faking `Queue` unless the same test dispatches a job.

```php
use Illuminate\Support\Facades\Queue;

Queue::fake();

dispatch(new SendOrderConfirmation($order->id));

Queue::assertPushed(SendOrderConfirmation::class);
```

## Auth Testing (Sanctum)

```php
use Laravel\Sanctum\Sanctum;

Sanctum::actingAs($user, ['project:read']);   // second arg: ability/scope list, omit for "all abilities"

$response = $this->getJson('/api/projects');
$response->assertOk();
```

`Sanctum::actingAs` is preferred over `actingAs()` when the endpoint checks token
abilities/scopes — plain `actingAs()` authenticates the user but carries no ability list.

## Authorization Tests (Policies/Gates)

```php
use Illuminate\Support\Facades\Gate;

$this->assertTrue(Gate::forUser($user)->allows('update', $project));
$this->assertFalse(Gate::forUser($otherUser)->allows('update', $project));
```

For HTTP-level authorization (does the endpoint actually enforce the policy), assert the
status code instead of the Gate directly:

```php
$response = actingAs($otherUser)->putJson("/api/projects/{$project->id}", [...]);
$response->assertForbidden(); // 403
```

Write both: a fast unit-level Gate assertion for the policy logic itself, and one feature
test per endpoint confirming the policy is actually wired in.

## Inertia Feature Tests

```php
use App\Models\User;
use Inertia\Testing\AssertableInertia;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

final class DashboardInertiaTest extends TestCase
{
    use RefreshDatabase;

    public function test_dashboard_inertia_props(): void
    {
        $user = User::factory()->create();

        $response = $this->actingAs($user)->get('/dashboard');

        $response->assertOk();
        $response->assertInertia(fn (AssertableInertia $page) => $page
            ->component('Dashboard')
            ->where('user.id', $user->id)
            ->has('projects')
        );
    }
}
```

Prefer `assertInertia` over raw JSON assertions — it fails with a readable diff against
the actual component/props tree instead of a raw JSON blob.

## Coverage, CI, and Test Configuration

- Enforce 80%+ coverage for unit + feature combined, not per-file — per-file minimums push
  people to write hollow tests just to hit the number on trivial files.
- Use `pcov` (faster) or `XDEBUG_MODE=coverage` in CI; pcov has no code-path overhead when
  not collecting coverage, xdebug does.
- `phpunit.xml`: set `DB_CONNECTION=sqlite`, `DB_DATABASE=:memory:` for the test env so
  suites run fast and never touch the dev/prod database. Keep a separate `.env.testing` if
  the project needs more than DB overrides (queue driver, mail driver, cache driver — fake
  or array/sync everywhere in tests).

Commands:

```
php artisan test                          # Pest or PHPUnit, whichever is configured
vendor/bin/phpunit
vendor/bin/pest
php artisan test --coverage --min=80      # fail the run under threshold
vendor/bin/pest --parallel                # Pest parallel runner, if ParaTest is installed
```

## Edge Cases and Failure Modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Test passes alone, fails in full suite | Shared mutable state (static properties, `Carbon::now()` not reset, cache not cleared) | Use `RefreshDatabase`; reset `Carbon::setTestNow()` in `afterEach`; avoid static test fixtures |
| Test is flaky (~intermittent) | Real time-of-day dependency, unseeded randomness, race condition in a queued job asserted synchronously | `Carbon::setTestNow($fixedInstant)`; seed factory Faker; `Queue::fake()` instead of asserting on real dispatch |
| Coverage number looks good but bugs still ship | Tests assert control flow was reached, not that the output/side effect is correct (asserting `assertOk()` without checking body/DB state) | Add outcome assertions — `assertJsonPath`, `assertDatabaseHas`, `assertSame` on returned values, not just status codes |
| Test breaks on unrelated refactor | Asserting on implementation details (mocking a concrete class instead of an interface, asserting private/internal method calls) | Assert on the public contract (return value, HTTP response, persisted rows, dispatched events) instead of *how* it got there |
| `RefreshDatabase` test suddenly slow | Running against `:memory:` SQLite forces re-migration per test; if the schema is large this dominates suite time | Switch to a transactional connection (file-based SQLite or a real test DB) so migrations run once, or split slow suites out |
| `assertDatabaseHas` passes but the feature is still broken | Asserting on a column the code writes regardless of business logic (e.g. `updated_at` always changes) | Assert on the specific field that encodes the behavior under test, not incidental columns |
| N+1 query regression not caught by tests | No test asserts query count | Add `DB::enableQueryLog()` + count assertion, or a package like `laravel-debugbar`'s query count in CI for hot endpoints |
| File upload test fails only in CI | Real `Storage` disk used instead of a fake, CI has no writable path or leftover files from a previous run | `Storage::fake('local')` (or the disk under test) at the top of every upload test |
| Job/notification test passes but nothing actually enqueues in prod | `Queue::fake()`/`Notification::fake()` intercepts the call — asserting `assertPushed`/`assertSentTo` verifies *dispatch*, not delivery | Fakes verify the app tried to do the right thing; pair with a separate smoke/integration check (or manual QA) that the real driver is wired for delivery |

## When to Reach for Integration vs Feature

- **Feature**: HTTP boundary in, HTTP/Inertia response out. Auth, validation, response
  shape. DB may be touched incidentally but isn't the point of the assertion.
- **Integration**: the DB/queue/external-service interaction *is* the point — e.g. a job
  that reads rows, calls an external API, and writes results back. Prefer faking the
  external API (`Http::fake()`) while letting the DB and queue actually run, so the test
  proves the wiring between them without hitting the network.
