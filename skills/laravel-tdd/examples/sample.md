# Worked Example: Archiving a Project (Pest, Feature layer)

Scenario: `PATCH /api/projects/{project}/archive` should let the owner archive their
project, and reject non-owners with a 403. This is what one full red-green-refactor pass
looks like, end to end.

## 1. RED — write the failing test first

`tests/Feature/ProjectArchiveTest.php`:

```php
<?php

use App\Models\Project;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;

use function Pest\Laravel\actingAs;
use function Pest\Laravel\assertDatabaseHas;

uses(RefreshDatabase::class);

test('owner can archive their project', function () {
    $user = User::factory()->create();
    $project = Project::factory()->for($user)->create(['archived_at' => null]);

    $response = actingAs($user)->patchJson("/api/projects/{$project->id}/archive");

    $response->assertOk();
    assertDatabaseHas('projects', [
        'id' => $project->id,
        'archived_at' => now()->toDateTimeString(),
    ]);
});

test('non-owner cannot archive a project', function () {
    $owner = User::factory()->create();
    $stranger = User::factory()->create();
    $project = Project::factory()->for($owner)->create(['archived_at' => null]);

    $response = actingAs($stranger)->patchJson("/api/projects/{$project->id}/archive");

    $response->assertForbidden();
});
```

Run it:

```
$ vendor/bin/pest --filter=ProjectArchiveTest

FAIL  Tests\Feature\ProjectArchiveTest
✗ owner can archive their project
  → 404 Not Found — route [PATCH /api/projects/{project}/archive] not defined.
```

Failing for the right reason (route doesn't exist yet) — not a typo or setup bug. Good to build.

## 2. GREEN — minimal implementation to pass

`routes/api.php`:

```php
Route::patch('/projects/{project}/archive', [ProjectController::class, 'archive'])
    ->middleware('auth:sanctum');
```

`app/Http/Controllers/ProjectController.php`:

```php
public function archive(Project $project): JsonResponse
{
    $this->authorize('update', $project);

    $project->update(['archived_at' => now()]);

    return response()->json($project->fresh());
}
```

`app/Policies/ProjectPolicy.php` (assuming an `update` ability already exists and checks
ownership — if not, add the minimal check):

```php
public function update(User $user, Project $project): bool
{
    return $user->id === $project->user_id;
}
```

Run again:

```
$ vendor/bin/pest --filter=ProjectArchiveTest

PASS  Tests\Feature\ProjectArchiveTest
✓ owner can archive their project
✓ non-owner cannot archive a project
```

## 3. REFACTOR — clean up while staying green

The controller method reaches straight into `update()` with a raw array — fine at this
size, but if a third test appears (e.g. "archiving dispatches an `ProjectArchived` event")
extract to a small action class instead of growing the controller. For this scope, no
refactor is needed — resist the urge to add abstraction the tests don't demand yet.

Re-run the full suite (not just the filtered test) to confirm nothing else broke:

```
$ vendor/bin/pest

Tests:    47 passed (112 assertions)
Duration: 1.8s
```

## What made this a complete cycle

- Test written and observed failing *before* any implementation existed (proves the test
  isn't a false positive).
- Implementation was the minimum to pass — no speculative "while I'm here" features.
- A second test (`non-owner cannot archive`) covers the authorization boundary, not just
  the happy path — both landed in the same file since they're the same behavior's two outcomes.
- Full suite re-run after, not just the new test — catches regressions the new code
  introduced elsewhere (e.g. a broadened route pattern shadowing another route).
