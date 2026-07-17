# Post-Flight — Reference

Deeper material that doesn't need to be reread on every run. Read this during
Phase 1 (stack detection), Phase 3 (reviewer dispatch), or when a run hits an
edge case SKILL.md doesn't spell out.

## Stack detection table (Phase 1)

| File | Stack | Build Command | Test Command | Lint Command |
|------|-------|---------------|--------------|--------------|
| `composer.json` | PHP / Laravel | — | `php artisan test` | `vendor/bin/pint --test` |
| `package.json` | Node / TypeScript | `npm run build` | `npm test` | `npm run lint` |
| `go.mod` | Go | `go build ./...` | `go test ./...` | `go vet ./...` |
| `Cargo.toml` | Rust | `cargo build` | `cargo test` | `cargo clippy` |
| `pyproject.toml` | Python | — | `pytest` | `ruff check .` |
| `build.gradle` | Java / Kotlin | `./gradlew build` | `./gradlew test` | — |

For Laravel projects specifically, also run:
- `vendor/bin/pint --test` (formatting)
- `vendor/bin/phpstan analyse` if phpstan is installed
- `composer validate`

If multiple project marker files exist (monorepo, or a Node frontend next to
a Go backend), run checks for **all** detected stacks — don't guess which
one the change touched, the diff in Phase 3 tells you that, but Phase 2
should still be exhaustive so a stack you didn't expect to be touched
doesn't silently go unchecked.

## Reviewer agent dispatch table (Phase 3)

| Files changed (by stack) | Agent to dispatch |
|---------------------------|-------------------|
| `.ts`/`.tsx`/`.js`/`.jsx`, Node/Next.js | `typescript-reviewer` |
| `.py`, Python | `python-reviewer` |
| Migrations, schema, complex queries | `database-reviewer` |
| Auth, secrets, API endpoints, crypto, payments | `security-reviewer` |
| Anything not covered above (incl. Go/Rust/Java/Kotlin/C++/Flutter — their dedicated reviewers were pruned 2026-07-14 as untouched stacks), or stack-agnostic quality concerns | `code-reviewer` (fallback) |

**Project-local reviewer agents take precedence when defined.** Check
`.claude/agents/` in the project before falling back to the global table —
a Laravel repo's `laravel-expert-reviewer` or `livewire-expert-reviewer`
knows the project's own conventions in a way the generic agent can't.

**Dispatch discipline:** only launch agents for domains where files actually
changed. A one-line typo fix in a Python file doesn't justify dispatching
`python-reviewer` — Phase 3 step 3 already says this, repeating it here because
it's the single most common way post-flight runs slower than it needs to.
Cap dispatch at roughly one agent per distinct stack/domain touched; if a
diff spans 6+ domains, that's usually a sign the plan itself was too broad
(flag it in Risk Flags rather than spinning up 6 parallel agents).

## Base branch detection

Phase 3 step 2 says "detect from git config or default to `master`/`main`."
Concretely:

```bash
git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@'
# falls back to:
git branch -l main master --format='%(refname:short)' | head -1
```

If neither resolves (fresh repo, no remote, no main/master branch), diff
against the first commit instead (`git diff $(git rev-list --max-parents=0 HEAD)...HEAD`)
and say so explicitly in Change Summary — don't silently diff against an
empty tree.

## Severity definitions

| Severity | Meaning | Where it shows up |
|---|---|---|
| CRITICAL | Security, data loss, or broken functionality | Must fix before merging; call out prominently even if the automated checks all passed |
| HIGH | Convention violations, likely bugs | Should fix before merging |
| MEDIUM | Edge cases, performance, style | Worth noting in the test plan, not a blocker |
| LOW | Nitpicks a reviewer agent surfaced but that don't change behavior | Fold into Change Summary or drop — don't give it its own Reviewer Findings tier, it clutters the report post-flight exists to keep short |

## Grouping test steps

Manual Test Plan groups by **feature area**, not by file — a single feature
block should read like a QA script for one user-facing capability, even if
it touched five files. Two features touched by the same PR get two blocks;
don't merge them just because the diff was one commit. If a plan's Manual
Test Hints section (see `light-plan`'s template) already groups by feature,
follow that grouping rather than re-deriving it from the diff.

## Edge cases

| Situation | What to do |
|---|---|
| No plan found anywhere in `.plans/`, `plans/`, `.autopilot/` | Hard stop per Phase 0 — do not improvise a plan from the diff alone, the whole point of the gate is that test steps need stated intent, not just observed change |
| Plan found but stale (references files/routes that no longer exist) | Note the mismatch in Change Summary, generate the test plan from the diff instead, and flag it as a Risk Flag ("plan appears stale — verify against actual diff") |
| Multiple plan files match the branch | Use the most recently modified one; mention the others exist in case the human meant a different one |
| No base branch resolves (see Base branch detection above) | Diff against the repo's first commit and say so |
| A stack's test suite doesn't exist yet (e.g. `pyproject.toml` present, no tests directory) | Report as SKIPPED with a one-line reason, not FAIL — an empty test suite isn't a failing one |
| Automated fix (Phase 2) changes behavior, not just formatting | Only auto-fix formatting/lint issues. Never auto-fix a failing test by changing test expectations — report it and let the human decide |
| A fix attempt still fails after one retry | Stop retrying (don't loop), report the failure clearly, and continue to Phase 3 — a stuck check shouldn't block the rest of the run |
| No reviewer agent matches any changed file's stack | Say so in Reviewer Findings ("no matching reviewer agent for `.sql`/`.proto`/etc.") rather than silently omitting the section |
| Diff is very large (100+ files, e.g. a dependency bump swept in) | Scope Phase 3 dispatch and the test plan to the files the plan's Scope section actually claims, and flag the rest as out-of-scope noise in Risk Flags rather than reviewing everything |
| Uncommitted changes exist beyond the diff being reviewed | Note them in Change Summary; don't fold uncommitted work into the reviewed diff or the test plan |

## Saving the report

Post-flight's output is conversational by default — presented in chat, not
written to disk. If the report needs to be archived (PR description, audit
trail), the human copies the final message; post-flight does not currently
own a persisted-report location. If you do write the report to a file
before presenting it (e.g. to self-check structure), `scripts/validate.sh`
checks it against `template.md`'s required sections — see that script's
header comment for usage.
