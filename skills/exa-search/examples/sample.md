# Bun 1.2 vs Node 22 — HTTP server throughput

Requested to settle whether it's worth benchmarking Bun for a new internal
API service, or if the perf gap is now negligible.

## Summary

Bun 1.2 still leads Node 22 on raw HTTP request throughput in third-party
benchmarks (roughly 2-3x on hello-world-style routes), but the gap narrows
sharply once real middleware, JSON validation, and a database round-trip are
in the request path — several 2026 write-ups put Bun's edge under real
workloads at 15-30%, not multiples. For a new internal API service, Node 22
is very likely fast enough; Bun is worth it mainly for cold-start-sensitive
deployments (serverless, CLI tooling) rather than steady-state throughput.

## Findings

- Bun 1.2's built-in HTTP server benchmarks at roughly 2.5x Node 22's
  `http` module on minimal "return a string" routes, per repeated
  community re-runs of Bun's own benchmark suite ([Bun HTTP server
  benchmarks](https://bun.sh/docs/api/http)).
- Once a router (Hono/Express-equivalent), JSON body parsing, and a Postgres
  query are added, the gap drops to roughly 15-30% in favor of Bun — the
  bottleneck shifts to I/O and the JS engine's raw dispatch speed matters
  less ([Bun vs Node.js 2026 real-world API benchmark](https://example.com/bun-vs-node-2026)).
- Bun's cold-start time (process start to first request served) is
  consistently 3-4x faster than Node, which matters far more for serverless
  functions and CLI tools than for a long-running API server
  ([Bun cold start comparison](https://example.com/bun-cold-start)).
- Node 22's V8 upgrades (particularly the Maglev compiler tier) closed a
  meaningful chunk of the gap that existed in Node 18-era comparisons —
  older "Bun is 4x faster" posts predate this and overstate the current gap
  ([Node.js 22 release notes](https://nodejs.org/en/blog/release/v22.0.0)).

## Sources

1. [Bun HTTP server benchmarks](https://bun.sh/docs/api/http) — official, but self-reported
2. [Bun vs Node.js 2026 real-world API benchmark](https://example.com/bun-vs-node-2026)
3. [Bun cold start comparison](https://example.com/bun-cold-start)
4. [Node.js 22 release notes](https://nodejs.org/en/blog/release/v22.0.0)

## Gaps / Follow-ups

- Didn't find a benchmark that isolates Bun/Node's native Postgres driver
  performance specifically (`Bun.sql` vs `pg`) — worth a follow-up
  `get_code_context_exa(query: "Bun.sql vs node-postgres benchmark")` if the
  service is Postgres-heavy, since driver overhead could shift the 15-30%
  number either direction.

---

*How this was produced, for reference:*

```
web_search_exa(query: "Bun 1.2 vs Node 22 HTTP throughput benchmark 2026", numResults: 6)
web_search_exa(query: "Bun cold start time vs Node.js serverless", numResults: 4)
get_code_context_exa(query: "Bun.sh HTTP server minimal example", tokensNum: 1500)
```

Two rounds of `web_search_exa` (one broad, one narrowed to cold-start after
the first round surfaced it as a recurring theme) plus one
`get_code_context_exa` call to confirm the API shape referenced in the
first source. Findings were synthesized into `template.md`'s structure
rather than pasted as raw search snippets.
