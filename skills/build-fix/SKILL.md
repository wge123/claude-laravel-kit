---
name: build-fix
description: >-
  Incrementally fix build and type errors with minimal, safe changes. Detects
  build system, parses errors, fixes one at a time, and re-verifies.
  TRIGGER when: build fails, type errors occur, compilation errors appear,
  user says "build is broken", "fix the build", "type error", or after any
  command that produces build/compilation errors.
  DO NOT TRIGGER when: user is asking about build configuration or setup,
  or errors are runtime (not compile-time).
origin: custom
---

# Build and Fix

Incrementally fix build and type errors with minimal, safe changes.

## When to Use

- Build fails after code changes
- Type errors from TypeScript, PHPStan, or other static analysis
- Compilation errors in any language
- After autopilot or large implementation sessions when the build breaks

## How It Works

### Step 1: Detect Build System

Identify the project's build tool and run the build:

| Indicator | Build Command |
|-----------|---------------|
| `composer.json` (PHP/Laravel) | `vendor/bin/pint --test && vendor/bin/phpstan analyse` |
| `package.json` with `build` script | `npm run build` or `pnpm build` |
| `tsconfig.json` (TypeScript only) | `npx tsc --noEmit` |
| `Cargo.toml` | `cargo build 2>&1` |
| `pom.xml` | `mvn compile` |
| `build.gradle` | `./gradlew compileJava` |
| `go.mod` | `go build ./...` |
| `pyproject.toml` | `python -m compileall -q .` or `mypy .` |

Less common tools (Make, CMake, Bazel, .NET, Elixir, Scala, Swift, Erlang),
monorepos, and cache/precedence gotchas: see `reference.md` → "Extended
build-system detection".

### Step 2: Parse and Group Errors

1. Run the build command and capture stderr
2. Group errors by file path
3. Sort by dependency order (fix imports/types before logic errors)
4. Count total errors for progress tracking

Per-tool output formats (tsc, ESLint, PHPStan, cargo, go, mypy, Gradle/Maven)
and how to extract file/line from each: see `reference.md` → "Per-tool
error-format notes".

### Step 3: Fix Loop (One Error at a Time)

For each error:

1. **Read the file** — Use Read tool to see error context (10 lines around the error)
2. **Diagnose** — Identify root cause (missing import, wrong type, syntax error)
3. **Fix minimally** — Use Edit tool for the smallest change that resolves the error
4. **Re-run build** — Verify the error is gone and no new errors introduced
5. **Move to next** — Continue with remaining errors

### Step 4: Guardrails

Stop and ask the user if:
- A fix introduces **more errors than it resolves**
- The **same error persists after 3 attempts** (likely a deeper issue)
- The fix requires **architectural changes** (not just a build fix)
- Build errors stem from **missing dependencies** (need `npm install`, `cargo add`, etc.)

Edge cases in applying these (flat error count but a regression, repeated
error *code* vs. repeated error, dependency in manifest but not installed,
etc.): see `reference.md` → "Guardrail decision table".

### Step 5: Summary

Fill out `template.md` and post it in chat: errors fixed (with file paths),
errors remaining, new errors introduced (should be "None"), and suggested
next steps for unresolved issues. See `examples/sample.md` for a filled
instance. If the summary needs to be saved to a file rather than just posted,
run `scripts/validate.sh <file>` on it afterward.

## Recovery Strategies

| Situation | Action |
|-----------|--------|
| Missing module/import | Check if package is installed; suggest install command |
| Type mismatch | Read both type definitions; fix the narrower type |
| Circular dependency | Identify cycle with import graph; suggest extraction |
| Version conflict | Check `package.json` / `Cargo.toml` for version constraints |
| Build tool misconfiguration | Read config file; compare with working defaults |

Fix one error at a time for safety. Prefer minimal diffs over refactoring.

Failure modes these don't cover — flaky builds, stale caches, generated
code, IDE-vs-CLI mismatches, circular type inference: see `reference.md` →
"Failure modes not covered by the guardrails".

## Bundled resources

- `template.md` — skeleton for the Step 5 summary. Fill it in and post it in
  chat; run `scripts/validate.sh` against it only if it's being saved to a
  file.
- `reference.md` — extended build-system table, per-tool error-format notes,
  the guardrail decision table, and failure modes beyond SKILL.md's scope.
  Read it when the project or the error doesn't fit the quick tables above.
- `examples/sample.md` — one complete worked example (TypeScript project,
  4 errors, 3 fixed, 1 stopped on a guardrail) showing the filled summary.
- `scripts/validate.sh <file>` — checks a saved summary file has all
  required sections and no leftover template placeholders.

## Examples

### Auto-triggered after build failure

```
$ php artisan test
ERROR: Type mismatch in app/Models/Job.php line 42
```

Build-fix activates: reads the file, fixes the type, re-runs the build.

### Explicit invocation

```
/build-fix
```

Detects build system, runs the build, and starts fixing errors one by one.
