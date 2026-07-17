# Coding Standards — Reference

Deeper material that doesn't belong in the SKILL.md workflow core: full naming
conventions, an extended code smell catalog, error-handling and async
patterns beyond the basics, decision tables for judgment calls, and common
review failure modes. Read this when SKILL.md's summary isn't enough to make
a call — not needed for a first pass.

## Naming Conventions (complete)

SKILL.md covers variables and functions. The rest:

| Kind | Convention | Example |
|---|---|---|
| Variable / function | camelCase | `marketSearchQuery`, `fetchMarketData` |
| Boolean | `is`/`has`/`should`/`can` prefix | `isUserAuthenticated`, `hasPermission`, `shouldRetry` |
| Constant (module-level, never reassigned) | UPPER_SNAKE_CASE | `MAX_RETRIES`, `DEBOUNCE_DELAY_MS` |
| Class / type / interface | PascalCase | `Market`, `UserRepository` |
| Private class field | leading `#` (native) or `_` (legacy) | `#cache`, `_internalState` |
| Generic type parameter | single uppercase letter or `T`-prefixed word | `T`, `TResult`, `TError` |
| Enum member | PascalCase (TS) | `Status.Active`, `Status.Resolved` |
| File | matches primary export's casing (see SKILL.md > File Naming) | `Button.tsx`, `useAuth.ts` |

Anti-patterns not already in SKILL.md:
- **Boolean trap in naming**: `getUser(true)` — the `true` means nothing at the call site. Name the parameter or use an options object: `getUser({ includeDeleted: true })`.
- **Hungarian notation**: `strName`, `arrItems` — TypeScript's type system already tells you the type; don't encode it in the name.
- **Abbreviation inconsistency**: picking `config` in one file and `cfg` in another for the same concept. Pick one per codebase and grep for the other before introducing a new abbreviation.

## Extended Code Smell Catalog

SKILL.md covers Long Functions, Deep Nesting, and Magic Numbers. The fuller list, with the signal that should make you stop and the fix:

| Smell | Signal | Fix |
|---|---|---|
| Long Functions | >50 lines, or you need to scroll to see the whole thing | Extract named sub-steps (SKILL.md example) |
| Deep Nesting | 4+ levels of `if`/`for` | Early returns / guard clauses |
| Magic Numbers | Bare literals with non-obvious meaning | Named constants |
| Duplicate Code | Same logic copy-pasted in 3+ places (rule of three — see below) | Extract shared function/module |
| Feature Envy | A function reaches into another object's internals more than its own | Move the function (or the logic it needs) onto that object |
| Primitive Obsession | A `string`/`number` stands in for a concept with its own rules (email, money, id) | Wrap in a type/branded type or small value class |
| God Object | One class/module owns unrelated responsibilities (e.g. a `UserManager` that also sends emails and formats invoices) | Split by responsibility (SRP) |
| Shotgun Surgery | One conceptual change requires edits across many unrelated files | Consolidate the scattered logic behind one seam |
| Speculative Generality | Abstraction/config/plugin hook built for a use case that doesn't exist yet | Delete it; YAGNI. Add it when the second real use case shows up |
| Long Parameter List | Function takes 4+ positional params, especially same-typed ones (`fn(a: string, b: string, c: string)`) | Options object with named fields |
| Stringly-Typed Code | Status/kind tracked as a free-form `string` instead of a union/enum | `'active' \| 'resolved' \| 'closed'` literal union |
| Shared Mutable State | Multiple functions/components read and write the same mutable object without a clear owner | Single owner + immutable updates, or a state container |

### The Rule of Three

Don't extract an abstraction on the first duplication — that's often premature and guesses the wrong shape. Duplicate once (2 occurrences) and note it; extract on the third occurrence, once the real shared shape is visible. Exception: duplicated *security-sensitive* or *correctness-critical* logic (auth checks, money math) — extract on the second occurrence, the cost of drift is too high to wait.

## Error Handling — Beyond try/catch

### Custom error classes

Use them when callers need to branch on error *type*, not just log a message:

```typescript
class NotFoundError extends Error {
  constructor(resource: string, id: string) {
    super(`${resource} ${id} not found`)
    this.name = 'NotFoundError'
  }
}

class ValidationError extends Error {
  constructor(public readonly fields: Record<string, string>) {
    super('Validation failed')
    this.name = 'ValidationError'
  }
}

// Caller branches on type, not message string
try {
  await getMarket(id)
} catch (error) {
  if (error instanceof NotFoundError) return res.status(404).json({ error: error.message })
  if (error instanceof ValidationError) return res.status(400).json({ errors: error.fields })
  throw error // unknown error: don't swallow it, let it surface
}
```

### Catch, log, or rethrow — pick one per catch block

Don't do all three (log AND rethrow AND swallow the original stack). Decision table:

| Situation | Action |
|---|---|
| You can meaningfully recover (retry, fallback value) | Catch, recover, don't log (recovery is the log) |
| You're at a boundary (API handler, job runner) that must convert to a response/exit code | Catch, translate to the boundary's error shape, log once |
| You can't recover and you're not the boundary | Don't catch — let it propagate. Catching only to `console.error` + `throw error` again adds noise without adding information |
| The error is expected and part of normal control flow (e.g. "not found") | Model it as a typed error or a return value (`Result<T, E>`), not a generic `Error` |

### Result/Either as an alternative to throw

For functions where failure is a normal, expected outcome (not exceptional), consider returning a discriminated union instead of throwing — it forces callers to handle the failure case at compile time:

```typescript
type Result<T, E = string> =
  | { ok: true; value: T }
  | { ok: false; error: E }

function parseMarketId(input: string): Result<string> {
  if (!/^[a-z0-9-]+$/.test(input)) return { ok: false, error: 'invalid market id format' }
  return { ok: true, value: input }
}

const result = parseMarketId(raw)
if (!result.ok) return res.status(400).json({ error: result.error })
// result.value is narrowed to string here
```

Use this for validation/parsing functions called in hot paths or in code where exceptions would be used for control flow. Keep `throw` for genuinely exceptional, unrecoverable conditions (network down, programmer errors, invariant violations).

## Async Patterns — Beyond Promise.all

| Need | Use |
|---|---|
| All independent calls must succeed, or the whole operation fails | `Promise.all` (SKILL.md) |
| Independent calls where partial failure is acceptable (e.g. dashboard widgets) | `Promise.allSettled`, then filter `status === 'fulfilled'` |
| Cancel an in-flight request (user navigates away, new search supersedes old) | `AbortController` — pass `signal` to `fetch`, call `controller.abort()` on cleanup |
| Retry a flaky call | Exponential backoff with a cap (see below), not a fixed-delay loop |
| Race a call against a timeout | `Promise.race([fetchData(), timeout(5000)])` |

### Exponential backoff (concrete)

```typescript
async function withRetry<T>(fn: () => Promise<T>, maxRetries = 3): Promise<T> {
  for (let attempt = 0; ; attempt++) {
    try {
      return await fn()
    } catch (error) {
      if (attempt >= maxRetries) throw error
      const delay = Math.min(1000 * 2 ** attempt, 30000)
      await new Promise((resolve) => setTimeout(resolve, delay))
    }
  }
}
```

### AbortController cancellation

```typescript
function useSearch(query: string) {
  useEffect(() => {
    const controller = new AbortController()
    fetch(`/api/search?q=${query}`, { signal: controller.signal })
      .then(handleResults)
      .catch((err) => { if (err.name !== 'AbortError') throw err })
    return () => controller.abort()
  }, [query])
}
```

### Common async failure modes

- **Unhandled rejection from a fire-and-forget call**: `doSomethingAsync()` without `await` or `.catch()` — if it rejects, it's an unhandled rejection that can crash a Node process. Either `await` it, `.catch()` it, or mark the intent explicit with a `void` operator plus a comment.
- **Race condition in concurrent state updates**: two async handlers both read-modify-write the same state; the second to resolve wins even if it started first. Fix: sequence through a queue, or make the update atomic (functional `setState(prev => ...)`, DB-level increment).
- **Awaiting inside a loop when calls are independent**: turns O(n) parallel time into O(n) sequential time. Collect promises, `Promise.all` them.

## Type Safety — When an Escape Hatch Is Acceptable

`any` is a last resort, not a shortcut for "I don't want to think about the type." Legitimate uses:

- **Untyped third-party library** with no `@types` package and no time to write a declaration file right now — prefer `unknown` + a narrowing function over bare `any`, and leave a `// TODO: type this` comment with the library name.
- **Gradual migration** of a JS codebase to TS — `any` at the boundary of not-yet-converted files is acceptable; track it (a lint rule counting `any` usages trending down is a good gate).
- **Test mocks/fixtures** where the full shape is irrelevant to what's being tested — prefer `Partial<T>` or `as unknown as T` over `any` even here when practical.

Prefer `unknown` over `any` whenever the value's shape isn't known: `unknown` forces a type check or cast before use, `any` silently disables type checking on everything downstream of it.

## File Organization — Edge Cases

- **Colocation vs centralization**: colocate a component's styles/tests/types next to it (`Button.tsx`, `Button.test.tsx`, `Button.module.css` in one folder) when they're only used by that component. Centralize (`types/`, `lib/utils/`) when the thing is shared across 3+ unrelated features — same rule-of-three logic as code duplication.
- **Barrel files (`index.ts` re-exporting a directory)**: convenient for consumers, but can create circular import chains that are hard to trace, and can defeat tree-shaking in some bundlers if not configured carefully. Use them at stable, small module boundaries (a `lib/api/` package's public surface); avoid them for large, fast-changing directories.
- **Monorepo package boundaries**: a file organization convention only holds within one package. When a util is needed by two packages, it becomes a package boundary decision (extract to a shared package), not a file-move — don't reach across `packages/*/src` with relative imports.

## JSDoc — Required Tags by Artifact Type

| Artifact | Required | Optional but encouraged |
|---|---|---|
| Public function (exported, used outside the file) | `@param` per parameter, `@returns` | `@throws`, `@example` |
| Public class | One-line class summary | `@example` of construction |
| Deprecated export | `@deprecated` with the replacement | migration note in the description |
| Internal/private function | None required — the name and a short `//` comment on WHY (if non-obvious) is enough; full JSDoc on internals is noise | — |
| Type/interface | Field-level comments only where the field's meaning isn't obvious from its name and type | — |

## Review Failure-Mode Triage

Quick symptom → likely-violated-principle → fix table for use during review:

| Symptom in the diff | Likely violated principle | Fix |
|---|---|---|
| Reviewer can't tell what a variable holds without reading its usage | Readability / naming | Rename descriptively |
| Same 10-line block appears in 3 files | DRY (past rule-of-three) | Extract shared function |
| New config option added "for flexibility," no current caller uses the non-default value | YAGNI | Remove until a real second use case exists |
| `.catch(() => {})` or bare `catch {}` | Error handling (swallowed error) | Handle, log at a boundary, or don't catch |
| Function signature grew a 5th boolean parameter | Long Parameter List | Options object |
| `// this is complicated` above 20 lines of nested logic | KISS / Deep Nesting | Early returns, extract sub-functions |
| Test named `test('works')` | Test Naming | Rename to state input → expected outcome |
| `any` with no comment explaining why | Type Safety | Add `unknown` + narrowing, or justify with a comment |
