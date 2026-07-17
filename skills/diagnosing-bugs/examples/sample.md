# Diagnosis: CSV export endpoint returns 500 for orgs with >10k rows

**Status:** fixed

## Symptom

User report: "Exporting orders to CSV works for small accounts but throws a 500 on our production org (Acme Corp, ~45k orders). Browser shows 'Export failed', server logs show `FATAL: connection terminated unexpectedly` with no stack trace pointing at our code."

## Phase 1 — Feedback loop

**Command:** `node scripts/repro-export.mjs --org=acme-fixture --rows=15000`

**Output when run:**
```
$ node scripts/repro-export.mjs --org=acme-fixture --rows=15000
Seeding fixture org with 15000 orders...
POST /api/orgs/acme-fixture/export/orders.csv
Error: connect ECONNRESET
    at TCP.onStreamRead (node:internal/stream_base_commons:217:20)
exit 1
```

Loop shape used: 6. Throwaway harness (seeds a local Postgres with N fake orders, hits the export route directly, asserts exit code).

Checklist:
- [x] Red-capable — reproduces the exact `connect ECONNRESET` seen in prod logs, not a generic failure
- [x] Deterministic — 10/10 runs at `--rows=15000`, 0/10 at `--rows=5000` (threshold, not flake)
- [x] Fast — 4.2s per run (fixture seed is the bulk of it, DB is a local Postgres via docker compose)
- [x] Agent-runnable unattended

## Phase 2 — Reproduce + minimise

- [x] Matches user's exact symptom: 500, no app-level stack trace, connection-reset flavor
- [x] Reproducible at 100% for row counts ≥ ~11k, 0% below
- [x] Captured symptom: `ECONNRESET` from the export route's DB client specifically, not the HTTP client

**Minimal repro:**
- Org with exactly **11,000** orders (bisected down from 15,000 — this is the threshold, not an arbitrary round number)
- The `orders.csv` export route (`/export/orders.csv`) — the `orders.json` API export does **not** trigger it at the same row count
- Default DB pool settings (unmodified `statement_timeout`)

## Phase 3 — Hypotheses

| # | Hypothesis | Falsifiable prediction | Status |
|---|---|---|---|
| 1 | Query has no `LIMIT`/streaming and the driver buffers the full result set, hitting a memory or timeout ceiling around 11k rows | If true, switching the query to a cursor/stream will make the bug disappear regardless of row count | confirmed |
| 2 | `statement_timeout` on the DB connection is set low enough that the unindexed `ORDER BY created_at` on 11k+ rows blows past it | If true, adding an index on `created_at` will raise the threshold row count, not eliminate the reset | ruled out |
| 3 | Reverse proxy (nginx) has a response buffer size that truncates large CSV bodies, and the backend sees the client disconnect as a reset | If true, the reset would show up client-side as a truncated file, not a backend `ECONNRESET` from the DB client | ruled out |

**User checkpoint:** User confirmed hypothesis #2 was tested last quarter for an unrelated slow-query issue and the index already exists on `created_at` — deprioritized #2 before testing, which is why it shows "ruled out" without a dedicated probe.

## Phase 4 — Instrumentation

| Probe | Tests hypothesis # | Tag | Result |
|---|---|---|---|
| Log row count + heap usage at query completion | 1 | `[DEBUG-9c1a]` | Heap jumps from 80MB → 640MB right before the reset, scaling linearly with row count — matches "buffering full result set" |
| Debugger breakpoint on the `pg` client's `query()` call, inspect `rowMode` | 1 | — | Confirms `rowMode` is unset (defaults to buffered array-of-objects, not streamed) |

**Perf branch:** baseline at 11k rows: 640MB heap, ~9s to first byte. After switching to `pg-query-stream`: 45MB heap (flat, independent of row count), ~200ms to first byte.

## Phase 5 — Fix + regression test

**Root cause:** The export route loaded the entire result set into memory via `pg`'s default buffered query mode before streaming it to the CSV writer. Above ~11k rows the buffered allocation plus concurrent request load exceeded the container's memory limit, and the OOM-killed connection surfaced to the client as `ECONNRESET`.

**Regression test seam:** `tests/integration/export.test.ts` — integration level, because the bug only manifests through the real DB connection under real row volume; a unit test mocking the DB client would hide exactly the buffering behavior at fault.

- [x] Failing test written (seeds 12k rows, asserts export completes and peak heap stays under 100MB) — watched it fail (OOM at ~11k, matching prod)
- [x] Fix applied: replaced buffered `pg.query()` with `pg-query-stream`, piped directly into the CSV writer
- [x] Test watched pass
- [x] Phase 1 loop re-run against original scenario (`--org=acme-fixture --rows=45000`, matching prod's actual size) — pass

**Fix summary:** Stream the orders query instead of buffering it, so export memory is constant regardless of org size.

## Phase 6 — Cleanup + post-mortem

- [x] Original repro no longer reproduces (`--rows=45000` now completes in ~3s)
- [x] Regression test passes
- [x] All `[DEBUG-9c1a]` instrumentation removed — `grep -rn 'DEBUG-9c1a' src/ tests/` returns nothing
- [x] No throwaway prototypes left (repro harness kept intentionally at `scripts/repro-export.mjs`, not throwaway — documented in its header)
- [x] Commit message: "fix(export): stream orders CSV instead of buffering full result set (fixes OOM/ECONNRESET above ~11k rows)"

**What would have prevented this bug?** Every other export route in the codebase already uses `pg-query-stream` — this one was written before that convention existed and never got migrated. Proposed to the user: audit remaining routes under `src/routes/export/` for the same buffered-query pattern (found via `grep -L 'query-stream' src/routes/export/*.ts`); one other route (`invoices.csv`) matched and was ticketed separately rather than fixed inline here, since it's outside this bug's minimal scope.
