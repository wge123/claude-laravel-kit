<!--
Worked example of a completed study dossier. Uses a fictional small repo
(acme/waxwing) so no claims are made about a real project — the point is the
shape and density of a good dossier, not real research. Note how it's smaller
than a typical fleet output (3 subsystems, not 4-8) — this one reflects a
small-repo study that still went through the fleet rather than the escape
hatch. Real dossiers for larger repos run 30-60k on disk; this is trimmed for
readability.
-->
---
repo: acme/waxwing
studied: 2026-07-14
commit: 4f2a9c1
---

# Waxwing — Study Dossier

## What it is (one paragraph)

Waxwing is an embedded job queue for Go: a library, not a service — it runs
in-process and persists queued jobs to a pluggable backend (SQLite by default,
Redis via an optional adapter) so jobs survive a process restart. Its core
mechanism is a single `Queue` struct that multiplexes enqueue/dequeue calls
over a worker pool with configurable concurrency and per-job retry/backoff.
There's a thin CLI (`cmd/waxwing`) for inspecting and requeuing jobs from a
running backend, built on the same public API consumers use. No network
server, no scheduler daemon — waxwing is a library that happens to ship a
debugging CLI alongside it.

## Architecture (end-to-end flow, load-bearing abstractions, with file paths)

1. A caller constructs a `Queue` via `queue.New(backend, opts...)` (`queue.go`)
   — `backend` implements the `Backend` interface (`backend.go`): `Enqueue`,
   `Dequeue`, `Ack`, `Nack`.
2. `Queue.Enqueue(job)` serializes the job payload (`encoding.go`, gob by
   default, pluggable via `Codec`) and calls `backend.Enqueue`.
3. `Queue.Start(ctx)` spins up `Concurrency` worker goroutines
   (`worker.go:Run`), each looping: `backend.Dequeue` (blocks on backend-native
   polling/pubsub) → decode → invoke the registered `Handler` for the job's
   `Type` → on success `backend.Ack`, on error `backend.Nack` which
   re-enqueues with backoff computed by `RetryPolicy` (`retry.go`).
4. The `Handler` registry (`registry.go`, a `map[string]Handler` guarded by a
   `sync.RWMutex`) is the main extension point — callers register handlers by
   job-type string before calling `Start`.
5. The SQLite backend (`backends/sqlite/sqlite.go`) implements polling-based
   `Dequeue` (a `SELECT ... WHERE status='pending' ORDER BY priority, id LIMIT
   1` inside a transaction using `SELECT ... FOR UPDATE`-equivalent locking via
   SQLite's `BEGIN IMMEDIATE`). The Redis backend (`backends/redis/redis.go`)
   uses `BLPOP` for genuinely blocking dequeue instead of polling.

Load-bearing abstractions: `Queue` (orchestrator), `Backend` (storage/transport
boundary), `Handler` (user code), `RetryPolicy` (backoff strategy interface).

## Subsystem map

### Core queue (`queue.go`, `worker.go`, `registry.go`, `retry.go`)
- Purpose: owns the worker pool lifecycle, handler dispatch, and retry/backoff
  logic — the part of waxwing that's backend-agnostic.
- Key files:
  | File | Role |
  |---|---|
  | `queue.go` | public `Queue` type, `New`/`Enqueue`/`Start`/`Stop` |
  | `worker.go` | per-worker goroutine loop, panic recovery around handler calls |
  | `registry.go` | job-type → `Handler` map |
  | `retry.go` | `RetryPolicy` interface + `ExponentialBackoff` default impl |
- Data flow: `Enqueue` → backend write; `Start` → N worker goroutines each
  pull-decode-dispatch-ack/nack in a loop until `ctx` is cancelled.

### Backends (`backend.go`, `backends/sqlite/`, `backends/redis/`)
- Purpose: pluggable persistence/transport — defines the contract the core
  queue depends on and ships two implementations.
- Key files:
  | File | Role |
  |---|---|
  | `backend.go` | `Backend` interface definition |
  | `backends/sqlite/sqlite.go` | default backend, polling dequeue, `modernc.org/sqlite` (no cgo) |
  | `backends/redis/redis.go` | optional backend (separate go.mod — see Gotchas), blocking dequeue via `BLPOP` |
- Data flow: core queue calls the interface; each backend owns its own
  connection lifecycle and schema/keyspace layout, invisible to the core.

### CLI (`cmd/waxwing/`)
- Purpose: operator tool for inspecting a running backend's queue state and
  manually requeuing/deleting stuck jobs, without needing to write Go code.
- Key files: `cmd/waxwing/main.go` (cobra command tree), `cmd/waxwing/inspect.go`
  (`waxwing inspect <backend-dsn>` — lists pending/in-flight/dead jobs),
  `cmd/waxwing/requeue.go`.
- Data flow: CLI constructs a `Backend` directly from a DSN flag (same
  `Backend` interface as library consumers) and calls its methods without
  going through `Queue` at all — it's a raw backend inspector, not a queue
  client.

## Domain model

A `Job` (`job.go`) is `{ID, Type string, Payload []byte, Priority int,
Attempts int, MaxAttempts int, NotBefore time.Time}`. `Type` is the only
dispatch key — there's no schema validation on `Payload`, it's opaque bytes
the registered `Handler` for that `Type` is responsible for decoding. Job
state (`pending`/`in-flight`/`done`/`dead`) is backend-owned, not modeled as a
shared Go type — each backend encodes it however suits its storage (a SQLite
`status` column vs. Redis list membership), which is why `Backend.Dequeue`
returns an opaque `*Job` with no visible state field.

## Extension points & public API

- **Backend interface** (`backend.go`): the primary extension point — anyone
  can write a new backend (Postgres, SQS, etc.) by implementing four methods.
- **Handler registration**: `Queue.Register(jobType string, h Handler)` before
  `Start`; `Handler` is `func(ctx context.Context, job *Job) error`.
- **RetryPolicy interface** (`retry.go`): swap `ExponentialBackoff` for a
  custom policy via `queue.WithRetryPolicy(...)`.
- **Codec interface** (`encoding.go`): swap gob for JSON/protobuf via
  `queue.WithCodec(...)`.
- No plugin/hook system beyond these four Go interfaces — extension is
  compile-time (implement an interface, pass it as an option), not
  runtime-discovered.

## How it's tested and built

- `go test ./...` covers core queue and SQLite backend heavily (table-driven
  tests in `queue_test.go`, `worker_test.go`); the Redis backend's tests
  (`backends/redis/redis_test.go`) are gated behind a `//go:build redis`
  tag and a running Redis instance — not run in the default CI job, only in a
  separate `redis` CI matrix leg (`.github/workflows/test.yml`).
- No mocking framework — the test suite runs the core queue against a real
  in-memory SQLite backend rather than a fake `Backend`, so core-queue tests
  double as SQLite-backend integration tests.
- Release: `.github/workflows/release.yml` tags-triggered, builds the CLI
  binary for 4 platforms via `goreleaser`; the library itself ships as source
  (no separate build step — Go modules).

## Gotchas & non-obvious decisions

- The Redis backend lives behind a separate `go.mod` in `backends/redis/` so
  the core library's dependency graph stays free of the Redis client —
  importing `backends/redis` pulls in `go-redis` only if you actually use it.
  Easy to miss: `go get acme/waxwing` alone does NOT get you the Redis
  backend; it's a separate module path.
- SQLite dequeue uses `BEGIN IMMEDIATE` rather than plain `BEGIN` specifically
  to avoid a lock-upgrade deadlock under concurrent workers (see comment at
  `backends/sqlite/sqlite.go:88`) — switching that back to a plain transaction
  reintroduces a real, previously-fixed bug, not just a style choice.
- `worker.go`'s panic recovery converts a panicking handler into a `Nack`
  (job retried) rather than a dead-letter — a handler that panics
  deterministically on a given payload will retry `MaxAttempts` times, each
  burning a full backoff window, before landing in the dead state. Not a bug,
  but surprising if you expect panics to dead-letter immediately.
- The CLI's `inspect` command talks to the backend directly, bypassing
  `Queue` entirely — it will show jobs a running `Queue` process has already
  claimed but not yet acked as "in-flight" with no worker-identity
  information, since that's not part of the `Backend` interface.

## Open questions

- `RetryPolicy.NextAttempt` receives the job's `Attempts` count but not the
  error that caused the `Nack` — unclear whether error-type-aware backoff
  (e.g. don't retry on a validation error) is an intentional non-goal or an
  unaddressed gap; no issue or comment settles it either way.
