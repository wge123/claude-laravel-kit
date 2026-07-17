# Test File Template

The artifact this skill produces is a test file, written BEFORE the implementation it
exercises. Two variants below — pick the one the project standardizes on (default: Pest).
Copy the relevant block, strip the comments, fill the slots.

## Pest (default)

```php
<?php

use App\Models\{{PRIMARY_MODEL}};
// use App\Models\{{RELATED_MODEL}};                          // uncomment if the scenario needs a related factory
use Illuminate\Foundation\Testing\RefreshDatabase;
// use Illuminate\Support\Facades\{{FAKE_FACADE}};             // uncomment per faked side effect: Queue, Bus, Mail, Notification, Event, Http

use function Pest\Laravel\actingAs;
use function Pest\Laravel\assertDatabaseHas;

uses(RefreshDatabase::class);
// ^ swap for DatabaseTransactions if schema is already migrated and you only need per-test rollback.
//   Drop entirely for pure-Unit tests that touch no database.

// beforeEach(function () {
//     $this->user = User::factory()->create();               // shared arrange step — only add if 2+ tests need it
// });

test('{{behavior described in plain English, present tense}}', function () {
    // Arrange — build the minimum state the behavior needs.
    // Prefer factories + states over manual attribute arrays.
    $user = {{PRIMARY_MODEL}}::factory()->create();

    // Act — the single call under test. One act per test; if you need two,
    // it's probably two tests.
    $response = actingAs($user)->postJson('/api/{{resource}}', [
        // {{payload fields — only what the behavior actually asserts on}}
    ]);

    // Assert — assert observable behavior (status, shape, side effects),
    // not implementation details (private method calls, internal state).
    $response->assertCreated();
    assertDatabaseHas('{{table}}', [
        // {{persisted fields worth asserting}}
    ]);
});

// Repeat test()/it() blocks for each behavior. One behavior per test —
// resist bundling "and also check X" into an unrelated test.
```

## PHPUnit (only when the project already standardizes on it)

```php
<?php

namespace Tests\{{Feature|Unit|Integration}};

use App\Models\{{PRIMARY_MODEL}};
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

final class {{SubjectUnderTest}}Test extends TestCase
{
    use RefreshDatabase;                                        // omit for pure-Unit tests with no DB

    public function test_{{behavior_in_snake_case}}(): void
    {
        // Arrange
        $user = {{PRIMARY_MODEL}}::factory()->create();

        // Act
        $response = $this->actingAs($user)->postJson('/api/{{resource}}', [
            // {{payload fields}}
        ]);

        // Assert
        $response->assertCreated();
        $this->assertDatabaseHas('{{table}}', [
            // {{persisted fields}}
        ]);
    }
}
```

## Slots to fill (both variants)

| Placeholder | How to fill it |
|---|---|
| `{{PRIMARY_MODEL}}` / `{{RELATED_MODEL}}` | The Eloquent model(s) the test's factories build. |
| `{{FAKE_FACADE}}` | Only the facades this specific test fakes — see `reference.md` § Fakes for the full list and assertion calls. |
| `{{behavior described in plain English}}` / `{{behavior_in_snake_case}}` | One sentence, one behavior. If the name needs "and", split into two tests. |
| `{{resource}}` / `{{table}}` | The route and table the behavior touches. |
| payload / persisted fields | Only fields the assertions actually check — don't pad with unrelated attributes. |
| `{{Feature|Unit|Integration}}` | Pick the layer per SKILL.md § Test Layers; determines the `tests/` subdirectory and namespace. |

## Before calling this artifact done

- [ ] Test fails for the right reason before any implementation exists (RED) — run it and read the failure.
- [ ] Minimal implementation makes it pass (GREEN) — no speculative extra behavior.
- [ ] Refactor pass keeps it green.
- [ ] Correct DB trait chosen (`reference.md` § Database Trait Decision Table if unsure).
- [ ] Placed under `tests/Unit/`, `tests/Feature/`, or `tests/Integration/` matching the layer.
- [ ] No real network/mail/queue calls — faked per `reference.md` § Fakes.
- [ ] `scripts/validate.sh <path-to-test-file>` passes.
