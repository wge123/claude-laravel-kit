# Worked Example — Add Comments to a Task

Feature: authenticated users can post a comment on a task they have access to.
This is `template.md` filled in for a real feature, showing the full slice.

## Migration

`database/migrations/2026_07_14_101500_create_task_comments_table.php`

```php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('task_comments', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('task_id')->constrained()->cascadeOnDelete();
            $table->foreignId('author_id')->constrained('users')->cascadeOnDelete();
            $table->text('body');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('task_comments');
    }
};
```

## Model

`app/Models/TaskComment.php`

```php
final class TaskComment extends Model
{
    use HasFactory;

    protected $fillable = ['task_id', 'author_id', 'body'];

    protected $casts = [
        'created_at' => 'datetime',
    ];

    public function task(): BelongsTo
    {
        return $this->belongsTo(Task::class);
    }

    public function author(): BelongsTo
    {
        return $this->belongsTo(User::class, 'author_id');
    }
}
```

## Form Request

`app/Http/Requests/StoreTaskCommentRequest.php`

```php
final class StoreTaskCommentRequest extends FormRequest
{
    public function authorize(): bool
    {
        $task = Task::findOrFail($this->route('task'));

        return $this->user()?->can('comment', $task) ?? false;
    }

    public function rules(): array
    {
        return [
            'body' => ['required', 'string', 'max:2000'],
        ];
    }

    public function toDto(): CreateTaskCommentData
    {
        return new CreateTaskCommentData(
            taskId: (int) $this->route('task'),
            authorId: $this->user()->id,
            body: $this->validated('body'),
        );
    }
}
```

## Action

`app/Actions/CreateTaskCommentAction.php`

```php
final class CreateTaskCommentAction
{
    public function __construct(private TaskCommentRepository $comments) {}

    public function handle(CreateTaskCommentData $data): TaskComment
    {
        $comment = $this->comments->create($data);

        event(new TaskCommentPosted($comment));

        return $comment;
    }
}
```

## Controller

`app/Http/Controllers/Api/TaskCommentController.php`

```php
final class TaskCommentController extends Controller
{
    public function __construct(private CreateTaskCommentAction $createComment) {}

    public function store(StoreTaskCommentRequest $request): JsonResponse
    {
        $comment = $this->createComment->handle($request->toDto());

        return response()->json([
            'success' => true,
            'data' => TaskCommentResource::make($comment),
            'error' => null,
            'meta' => null,
        ], 201);
    }
}
```

## API Resource

`app/Http/Resources/TaskCommentResource.php`

```php
final class TaskCommentResource extends JsonResource
{
    public function toArray($request): array
    {
        return [
            'id' => $this->id,
            'body' => $this->body,
            'author' => [
                'id' => $this->author->id,
                'name' => $this->author->name,
            ],
            'created_at' => $this->created_at,
        ];
    }
}
```

## Route

`routes/api.php`

```php
Route::middleware('auth:sanctum')->scopeBindings()->group(function () {
    Route::post('/tasks/{task}/comments', [TaskCommentController::class, 'store'])
        ->name('task-comments.store');
});
```

## Why this shape

- `authorize()` checks a `comment` policy ability on the specific `Task`, not
  a blanket `true` — matches the checklist in template.md.
- The Action fires a `TaskCommentPosted` event for side effects (e.g. notify
  watchers) instead of doing that work inline — keeps `handle()` to one
  responsibility, per the Controller/Service/Action table in reference.md.
- The Resource whitelists fields and nests a minimal `author` shape rather
  than exposing the full `User` model — avoids the over-exposure pitfall in
  reference.md.
- Route uses `scopeBindings()` because the comment is nested under a
  specific task; without it, `{task}` and the comment write are not
  guaranteed to agree on tenancy/ownership.
