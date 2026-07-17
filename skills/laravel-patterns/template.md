# Feature Scaffold Template

The primary output of this skill is a small set of files implementing one Laravel
feature (a resource: model + migration + validation + write path + read path).
Copy the blocks below, replace every `{{Placeholder}}`, and delete whatever the
feature doesn't need (e.g. skip the Action if the write is trivial enough for the
service/controller directly — see reference.md's Controller vs Service vs Action
table before dropping it).

Naming: `{{Resource}}` = StudlyCase singular (`Project`), `{{resources}}` =
snake_case plural table name (`projects`), `{{resource}}` = camelCase singular
variable name (`project`).

## 1. Migration — `database/migrations/{{YYYY_MM_DD_HHMMSS}}_create_{{resources}}_table.php`

```php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('{{resources}}', function (Blueprint $table): void {
            $table->id();
            // {{FK}}: foreignId + constrained + explicit delete behavior — don't leave delete behavior implicit
            $table->foreignId('{{owner}}_id')->constrained()->cascadeOnDelete();
            // {{Columns}}: real columns for this feature, not a guess — check the actual fields being captured
            $table->string('{{column}}', 255);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('{{resources}}');
    }
};
```

## 2. Model — `app/Models/{{Resource}}.php`

```php
final class {{Resource}} extends Model
{
    use HasFactory;

    // {{Fillable}}: list every mass-assignable column explicitly; never leave this empty with $guarded = []
    protected $fillable = ['{{column}}', '{{owner}}_id'];

    // {{Casts}}: cast enums/dates/money here instead of casting ad hoc at call sites
    protected $casts = [
        'created_at' => 'datetime',
    ];

    public function {{owner}}(): BelongsTo
    {
        return $this->belongsTo({{Owner}}::class);
    }

    // {{Scope}}: add scopeActive()/scopeOwnedBy() etc. only if 2+ call sites need the same filter
}
```

## 3. Form Request — `app/Http/Requests/Store{{Resource}}Request.php`

```php
final class Store{{Resource}}Request extends FormRequest
{
    public function authorize(): bool
    {
        // {{Authz}}: real policy check, not `return true` — see laravel-security skill for policy patterns
        return $this->user()?->can('create', {{Resource}}::class) ?? false;
    }

    public function rules(): array
    {
        return [
            // {{Rules}}: one line per field actually accepted from the client
            '{{column}}' => ['required', 'string', 'max:255'],
        ];
    }

    public function toDto(): Create{{Resource}}Data
    {
        return new Create{{Resource}}Data(
            {{column}}: $this->validated('{{column}}'),
        );
    }
}
```

## 4. Action — `app/Actions/Create{{Resource}}Action.php`

```php
final class Create{{Resource}}Action
{
    public function __construct(private {{Resource}}Repository ${{resources}}) {}

    public function handle(Create{{Resource}}Data $data): {{Resource}}
    {
        // {{Logic}}: single use case only — if this grows a second responsibility, split into a Service instead
        return $this->{{resources}}->create($data);
    }
}
```

## 5. Controller — `app/Http/Controllers/{{Resource}}Controller.php`

```php
final class {{Resource}}Controller extends Controller
{
    public function __construct(private Create{{Resource}}Action $create{{Resource}}) {}

    public function store(Store{{Resource}}Request $request): JsonResponse
    {
        ${{resource}} = $this->create{{Resource}}->handle($request->toDto());

        return response()->json([
            'success' => true,
            'data' => {{Resource}}Resource::make(${{resource}}),
            'error' => null,
            'meta' => null,
        ], 201);
    }
}
```

## 6. API Resource — `app/Http/Resources/{{Resource}}Resource.php`

```php
final class {{Resource}}Resource extends JsonResource
{
    public function toArray($request): array
    {
        // {{Fields}}: whitelist output fields explicitly — never `...$this->resource->toArray()`
        return [
            'id' => $this->id,
            '{{column}}' => $this->{{column}},
            'created_at' => $this->created_at,
        ];
    }
}
```

## 7. Route — `routes/api.php`

```php
Route::middleware('auth:sanctum')->group(function () {
    // {{Scoping}}: add Route::scopeBindings() if this route nests under a parent resource
    Route::apiResource('{{resources}}', {{Resource}}Controller::class)->only(['store', 'index', 'show']);
});
```

## Checklist before calling the feature done

- [ ] Migration `down()` actually reverses `up()`
- [ ] `$fillable` matches the form request's `rules()` exactly (no drift)
- [ ] Authorization in the Form Request is a real policy call, not `true`
- [ ] Controller method has no direct `DB::` or `Model::query()` calls (that belongs in the Action/repository)
- [ ] API Resource only exposes fields intended for the client (checked against reference.md's mass-assignment/over-exposure note)
- [ ] Route uses scoped bindings if nested under a parent resource
