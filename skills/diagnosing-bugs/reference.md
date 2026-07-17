# Diagnosing Bugs — Reference

Deeper material that would bloat SKILL.md's workflow core. Read the section you need, when you need it — this file isn't meant to be read front-to-back.

## HITL script template (Phase 1, loop shape #10)

Last resort — only when no automatable seam exists at all. Write this to a scratch file, edit the `--- edit below ---` block, run it. It structures a human as the probe so the loop stays a loop instead of becoming unstructured back-and-forth chat.

```bash
#!/usr/bin/env bash
# Human-in-the-loop reproduction loop.
# step "<instruction>"     → show instruction, wait for Enter
# capture VAR "<question>" → show question, read response into VAR
# At the end, captured values print as KEY=VALUE for the agent to parse.
set -euo pipefail

step() {
  printf '\n>>> %s\n' "$1"
  read -r -p "    [Enter when done] " _
}

capture() {
  local var="$1" question="$2" answer
  printf '\n>>> %s\n' "$question"
  read -r -p "    > " answer
  printf -v "$var" '%s' "$answer"
}

# --- edit below ---------------------------------------------------------
step "Open the app at http://localhost:3000 and sign in."
capture ERRORED "Click the 'Export' button. Did it throw an error? (y/n)"
capture ERROR_MSG "Paste the error message (or 'none'):"
# --- edit above ---------------------------------------------------------

printf '\n--- Captured ---\n'
printf 'ERRORED=%s\n' "$ERRORED"
printf 'ERROR_MSG=%s\n' "$ERROR_MSG"
```

Keep `step`/`capture` calls in execution order; each `capture` becomes one line of structured signal you can act on without re-asking the human to re-describe what they saw.

## Loop-construction cheat sheet, by stack

SKILL.md's Phase 1 list gives loop *shapes* in priority order. This table fills in concrete tools per stack so you're not guessing at invocation syntax mid-diagnosis.

| Stack | Failing test | HTTP/CLI probe | Trace replay | Fuzz/property |
|---|---|---|---|---|
| Node/TS | `vitest run <file> -t <name>` / `jest <file>` | `curl -sv`, `httpie` | save request body → `node repro.mjs` with `fetch` | `fast-check` |
| Python | `pytest -x <file>::<test> -q` | `httpx`/`requests` one-liner | `pickle`/JSON dump → replay script | `hypothesis` |
| Go | `go test -run TestName -v ./...` | `curl`, or a `main.go` scratch file | capture struct → `go run repro.go` | `testing/quick`, `gopter` |
| Ruby/Rails | `bin/rspec spec/path_spec.rb -e "name"` | `curl`, `rails runner` | `rails console` replaying a serialized job payload | `rantly` |
| PHP/Laravel | `php artisan test --filter=testName` (Pest: `./vendor/bin/pest --filter=name`) | `curl`, `php artisan tinker` | replay a queued job payload via `tinker` | — |
| Java/Kotlin | `./gradlew test --tests "ClassTest.method"` | `curl` | serialize the offending object → replay harness | jqwik |
| Frontend/DOM | Playwright/Testing Library component test | Playwright script hitting the running dev server | HAR replay via Playwright `route.fulfill` | — |
| SQL/DB | — | `psql -c "<query>"` / `EXPLAIN ANALYZE` | pg dump of the offending rows → local DB | — |

If your stack isn't listed, the shape still applies — find the equivalent single-file/single-command invocation for that ecosystem's test runner and HTTP client before falling back further down the Phase 1 list.

## Perf-branch profiler reference (Phase 4)

Logs lie about timing; profilers don't. Pick the narrowest tool that reaches the suspected layer:

| Layer | Tool | Notes |
|---|---|---|
| Node/TS CPU | `node --prof` + `node --prof-process`, or `0x` | Flamegraph > raw samples for spotting hot frames |
| Node/TS async | `--inspect` + Chrome DevTools Performance tab | Catches event-loop blocking, not just CPU |
| Python CPU | `py-spy record -o out.svg -- python script.py` | No code changes needed, works on running procs |
| Python line-level | `line_profiler` (`kernprof -lv`) | Only after `py-spy` narrows the function |
| Go | `pprof` (`go tool pprof`), `go test -cpuprofile` | Also has a built-in memory profiler |
| Browser render | Chrome DevTools Performance panel, `performance.now()` markers | Look for layout thrashing, not just JS time |
| SQL | `EXPLAIN ANALYZE` (Postgres/MySQL) | Compare planned vs actual rows — mismatch = stale stats or missing index |
| System-level | `strace`/`dtrace`, `perf record` | Reach for these only when the language-level tool can't see the syscall/IO layer |

Baseline first, always: capture the *current* number before touching anything. "Feels faster" is not a measurement.

## Non-deterministic bug playbook (extends Phase 2)

Raising the reproduction rate is the actual work; these are the levers, roughly cheapest-first:

1. **Loop the trigger.** Run the repro N times in a shell loop (`for i in $(seq 1 100); do ...; done`) and count failures — this alone tells you if you're at 1% or 50%.
2. **Parallelise the loop.** Race conditions often need concurrent load to manifest; sequential loops can sit at 0% forever.
3. **Narrow the timing window.** Add `sleep`/`setTimeout` at suspected race points to *widen* the window artificially — if that raises the failure rate, you've found the race's location even before you've found its cause.
4. **Add stress.** CPU load (`stress-ng`), memory pressure, or artificial network latency (`tc qdisc`, Chrome DevTools throttling) can surface timing bugs invisible on a quiet dev machine.
5. **Pin everything pinnable.** Seed RNGs, freeze `Date.now()`/`time.time()`, isolate the filesystem (tmpdir per run), stub network — each pinned variable removes one source of run-to-run variance that isn't the bug itself.
6. **Language-level race detectors.** Go: `go test -race`. Rust: `cargo test` under Miri or `loom`. C/C++: ThreadSanitizer (`-fsanitize=thread`). These catch races statically-ish without needing a high natural reproduction rate at all.

Stop raising the rate once you're comfortably above ~20–30% — past that, effort is better spent in Phase 3/4 than squeezing the loop further.

## Common failure modes / anti-patterns

Signals you've slipped out of the discipline mid-diagnosis:

| Anti-pattern | Symptom | Correction |
|---|---|---|
| **Shotgun debugging** | Changing several things at once "to see if it helps" | Phase 4 rule: one variable at a time, each tied to a hypothesis |
| **Print-and-pray** | `console.log` sprayed across the whole file, no tags, no hypothesis behind them | Tag every log (`[DEBUG-xxxx]`), and only place ones that distinguish two specific hypotheses |
| **Premature theorizing** | Reading code and proposing a fix before a red-capable loop exists | Phase 1's completion criterion is a hard gate — no loop, no Phase 2 |
| **Fixing the nearby bug** | The loop goes green, but it wasn't reproducing the user's exact symptom | Phase 2's first checklist item exists specifically to catch this — re-verify against the original report |
| **Silent workaround** | Adding a `sleep`, `try/catch` swallow, or retry that hides the symptom without explaining it | Not a fix until the hypothesis is confirmed; a workaround without a root cause is a ticking regression |
| **Skipping minimisation** | Jumping from "it's red" straight to hypothesis-testing on the full, unminimised repro | Wastes Phase 3/4 effort chasing irrelevant moving parts; minimise first |
| **Untagged instrumentation left behind** | Debug logs ship to production because cleanup was "eyeballed" | The tag prefix convention exists so cleanup is one `grep`, not a re-read of the diff |
| **Declaring victory on green without re-running the original scenario** | Regression test passes but the *original* (un-minimised) repro was never re-checked | Phase 5's last step explicitly re-runs the Phase 1 loop against the original scenario, not just the minimized one |

## Debug tag conventions by language

The `[DEBUG-xxxx]` prefix (Phase 4) needs to survive a `grep` cleanup regardless of language-native logging syntax:

- JS/TS: `console.log('[DEBUG-a4f2]', value)`
- Python: `print(f"[DEBUG-a4f2] {value}")` or `logging.debug("[DEBUG-a4f2] %s", value)`
- Go: `log.Printf("[DEBUG-a4f2] %+v", value)`
- Ruby: `puts "[DEBUG-a4f2] #{value}"`
- PHP: `error_log("[DEBUG-a4f2] " . print_r($value, true));`
- SQL (ad hoc): `-- DEBUG-a4f2` comment above the scratch query, so it's greppable too

Generate the 4-hex suffix once per diagnosis session (e.g. random 4 chars) and reuse it for every probe in that session — this lets `grep '\[DEBUG-a4f2\]'` at Phase 6 cleanup catch every instance in one pass even across multiple files.
