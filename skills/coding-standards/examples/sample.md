<!-- Worked example of the coding-standards skill's output. Filled from ../template.md. -->

# Code Quality Review: `lib/retry.ts`, `lib/api/fetchMarket.ts`

## Scope

- Files reviewed: `lib/retry.ts`, `lib/api/fetchMarket.ts`
- Commit / PR / branch: PR #482 — "add retry wrapper for market fetches"
- Reviewer: coding-standards skill
- Date: 2026-07-14

## Summary

Solid direction — a shared retry wrapper is the right fix for the flaky
upstream calls — but the implementation has a mutation bug, an unexplained
magic number, and swallows the original error on the final failure.

## Findings

### Critical

| File:Line | Principle / Smell | Issue | Suggested Fix |
|---|---|---|---|
| `lib/retry.ts:14` | Error handling (swallowed error) | `catch (e) { throw new Error('retry failed') }` discards the original error and stack trace, so the real upstream failure (e.g. 503 vs DNS failure) is unrecoverable from logs. | `throw new Error('retry failed', { cause: e })`, or rethrow `e` directly once retries are exhausted. |
| `lib/api/fetchMarket.ts:22` | Immutability | `market.tags.push(inferredTag)` mutates the shared `market` object returned from cache; a second caller reading the cached object sees the mutated array. | `return { ...market, tags: [...market.tags, inferredTag] }` |

### Moderate

| File:Line | Principle / Smell | Issue | Suggested Fix |
|---|---|---|---|
| `lib/retry.ts:8` | Magic numbers | `if (attempt > 3)` and `setTimeout(cb, 500 * attempt)` — retry count and backoff base are unexplained literals. | `const MAX_RETRIES = 3` and `const BACKOFF_BASE_MS = 500`, per reference.md's exponential backoff pattern (consider capping with `Math.min(..., 30000)`). |
| `lib/api/fetchMarket.ts:31` | Type safety | `function normalizeMarket(raw: any)` — `raw` is the parsed fetch response body, whose shape is known (it's this project's own API). | Define a `MarketResponse` interface for the wire shape and type the parameter against it. |

### Minor / Nit

| File:Line | Principle / Smell | Issue | Suggested Fix |
|---|---|---|---|
| `lib/retry.ts:1` | Naming | Function is named `doRetry` — noun-ish, doesn't read as an action. | Rename to `withRetry` (verb-first, matches the async-wrapper convention used elsewhere in `lib/`). |

## Code Smells Observed

- [ ] Long function (>50 lines)
- [ ] Deep nesting (4+ levels)
- [x] Magic numbers
- [ ] Duplicate code (past the rule of three)
- [ ] Feature envy
- [ ] Primitive obsession
- [ ] God object
- [ ] Shotgun surgery
- [ ] Speculative generality
- [ ] Long parameter list
- [ ] Stringly-typed code
- [x] Shared mutable state

## Positive Notes

- Centralizing retry logic in one `lib/retry.ts` instead of duplicating
  try/catch loops at each call site is the right call — this is exactly the
  kind of extraction the rule-of-three is meant to encourage once a second
  caller (a third is already planned for `fetchOrders`) shows up.
- `fetchMarket.ts` already checks `response.ok` before parsing the body,
  which most PRs in this repo forget.

## Recommendation

Request changes — the mutation bug and swallowed error are both correctness
issues, not style nits, and should be fixed before merge. The magic-number
and `any` findings can be follow-ups if time-boxed, but are cheap enough to
fix in the same pass.

## Checklist

- [x] Naming is descriptive (variables, functions, booleans read as predicates)
- [ ] No direct mutation (spread/copy used instead of push/assign-in-place) — fails, see Critical findings
- [ ] Errors handled explicitly — not swallowed, not logged-and-rethrown redundantly — fails, see Critical findings
- [ ] No unexplained `any` (see reference.md > Type Safety escape hatches) — fails, see Moderate findings
- [x] Functions are single-purpose and reasonably sized
- [ ] No magic numbers (named constants used) — fails, see Moderate findings
- [x] Comments explain WHY, not WHAT
- [x] Tests follow AAA pattern with descriptive, outcome-based names
