# Build-Fix Reference

Deeper material for Steps 1–4 of `SKILL.md`. Read this when the quick tables
in SKILL.md don't cover the project in front of you — an uncommon build tool,
a monorepo, a flaky failure, or a guardrail call that isn't clear-cut.

## Extended build-system detection

SKILL.md's table covers the common single-tool cases. These are the ones it
doesn't:

| Indicator | Build Command | Notes |
|-----------|---------------|-------|
| `Makefile` with no other indicator | `make build` or `make` (read the file for the real target name — don't assume `build` exists) | Read the Makefile first; targets vary wildly |
| `CMakeLists.txt` | `cmake --build build/` (configure first if `build/` doesn't exist: `cmake -B build`) | |
| `BUILD` / `BUILD.bazel` + `WORKSPACE` | `bazel build //...` | Slow first run (cache cold); don't mistake cache-fill time for a hang |
| `mix.exs` (Elixir) | `mix compile` | Warnings-as-errors only if `--warnings-as-errors` passed — check `mix.exs` |
| `build.sbt` (Scala) | `sbt compile` | JVM startup is slow; don't re-run more than needed |
| `*.csproj` / `*.sln` (.NET) | `dotnet build` | |
| `Package.swift` | `swift build` | |
| `rebar.config` (Erlang) | `rebar3 compile` | |
| Multiple indicators in one repo (monorepo) | Build the changed package(s) only, not the whole repo | See "Monorepos" below |
| Only a lockfile present, no `build` script | There may be no build step — check for a `typecheck`/`check`/`verify` script before assuming `tsc --noEmit` | Don't invent a build command the project doesn't use |

**Precedence when multiple indicators exist in the same directory:** prefer
the tool with a lockfile present (`package-lock.json`/`pnpm-lock.yaml` over a
bare `package.json`; `composer.lock` over a bare `composer.json`) — it tells
you which tool actually ran last. If genuinely ambiguous, ask rather than
guess; running the wrong build wastes a full cycle.

### Monorepos

- Identify the changed package(s) from `git diff --name-only` and scope the
  build to those (`npm run build --workspace=<pkg>`, `nx build <pkg>`,
  `turbo run build --filter=<pkg>`, `cargo build -p <crate>`).
- A monorepo-wide build failure that predates your change is not your bug —
  confirm with `git stash && <build>` before spending fix cycles on it.
- Some monorepo tools (Nx, Turborepo) cache build results. A green build from
  cache can hide a real error in a file that wasn't invalidated — pass the
  no-cache flag (`--skip-nx-cache`, `--force`) once per session to be sure.

## Per-tool error-format notes (Step 2: Parse and Group Errors)

Knowing the shape of each tool's output makes grouping-by-file mechanical
instead of guesswork:

| Tool | Format | Extraction notes |
|------|--------|-------------------|
| `tsc` | `file.ts(line,col): error TSxxxx: message` | Group by file; the `TSxxxx` code is stable and worth remembering across a session (e.g. TS2322 = type mismatch) |
| ESLint | `file.ts\n  line:col  error  message  rule-name` (stylish) or JSON with `-f json` | Prefer `-f json` when parsing programmatically — the stylish format's indentation is easy to misparse |
| PHPStan | `------ -------------------------\n Line   app/File.php\n------ -------------------------\n  42    message` | Use `--error-format=json` if grouping across many files |
| Pint (Laravel) | File list with pass/fail, no line numbers on failure alone | Run `--test -v` for the diff, not just pass/fail |
| `cargo build` | `error[Exxxx]: message\n  --> src/file.rs:line:col` | The `-->` line is the location; `error[Exxxx]` codes map to `rustc --explain Exxxx` |
| `go build` / `go vet` | `file.go:line:col: message` | No error codes; message text is the only signal |
| `mypy` | `file.py:line: error: message  [error-code]` | The bracketed `[error-code]` at end of line is filterable |
| Gradle / Maven | Buried in verbose build log | Grep for `error:` / `ERROR` and `BUILD FAILED`; don't try to parse the full log |

Sort errors so that **type/import errors resolve before logic errors** in the
same file — a missing import can cascade into a dozen downstream "unknown
symbol" errors that vanish once the import is fixed. Fixing those in file
order instead wastes cycles on symptoms.

## Guardrail decision table (Step 4)

SKILL.md lists the four stop conditions. Use this table when it's unclear
whether a given situation qualifies:

| Situation | Guardrail? | Why |
|-----------|-----------|-----|
| Fix resolves the target error but a previously-passing file now fails | Yes — stop | "More errors than it resolves" even if net count is flat; a regression in working code is worse than an unfixed error |
| Same error message, same file, 3rd attempt with a different fix | Yes — stop | Signals a wrong mental model of the root cause, not a hard error |
| Same *error code* but different files/messages, 3rd occurrence | No — keep going | This is a pattern (e.g. a repo-wide missing type), not a stuck fix; consider fixing the pattern's source once instead of file-by-file |
| Fix requires renaming a widely-used public function/type | Yes — stop | Architectural; ripple effects outside build-fix's blast radius |
| Fix requires adding a null check / narrowing a type at the call site | No — keep going | Minimal, local, in scope |
| `Cannot find module 'x'` and `x` is not in `package.json`/`composer.json` | Yes — stop, suggest install command | Don't silently add dependencies; that's a scope and security decision |
| `Cannot find module 'x'` and `x` **is** in the manifest but not installed | No — keep going after suggesting `npm install`/`composer install`, then retry | This is an environment sync issue, not a code fix; one retry after install is fine |
| Version constraint conflict resolvable by a patch-level bump | Borderline — ask | Technically minimal but touches the lockfile; user may have pinned for a reason |

## Failure modes not covered by the guardrails

- **Flaky/non-deterministic build** (e.g. race in a codegen step, timeout in
  a slow type-checker): re-run once before concluding an error is real. If it
  disappears on re-run, note it in "New errors introduced" as flaky rather
  than fixing phantom code.
- **Stale build cache**: an error that doesn't match the current file content
  (line numbers off, or referencing already-fixed code) usually means a
  cache. Clear it once (`rm -rf .next`, `cargo clean`, `--force` flags) before
  trusting the output.
- **Generated code errors** (`.d.ts`, ORM-generated models, protobuf output):
  never hand-edit generated files. Fix the generator input/config instead, or
  flag as "Remaining — needs regeneration" if the generator isn't runnable
  from this session.
- **IDE vs CLI mismatch**: the user reports an error their editor shows but
  the CLI build doesn't reproduce. Trust the CLI build command from SKILL.md
  Step 1 — it's the one CI actually runs. Note the discrepancy rather than
  chasing the editor's state.
- **Circular type inference** (TS/Rust generics referencing each other):
  usually needs an explicit type annotation to break the cycle rather than a
  logic fix. If breaking it requires restructuring the types, that's the
  "architectural change" guardrail.

## Bundled resources cross-reference

- `template.md` — the Step 5 summary skeleton.
- `examples/sample.md` — one filled worked example.
- `scripts/validate.sh` — structural check for a saved summary file.
