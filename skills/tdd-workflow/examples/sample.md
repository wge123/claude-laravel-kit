# TDD Cycle Log: Redis-unavailable search fallback

## User Journey
As a user, I want to search for markets semantically, so that I can find relevant
markets even without exact keywords — and still get results if the vector search
backend is down.

## Test Cases
- [x] returns relevant markets for query (Redis healthy)
- [x] handles empty query gracefully
- [x] falls back to substring search when Redis unavailable
- [ ] sorts results by similarity score (deferred to next cycle — see Outstanding)

## RED Evidence
**Test target:** `npm test -- search.test.ts -t "falls back to substring search"`
**RED type:** Runtime RED (compiled + executed + failed)
```
FAIL src/lib/search.test.ts
  Semantic Search
    ✓ returns relevant markets for query (12ms)
    ✓ handles empty query gracefully (3ms)
    ✕ falls back to substring search when Redis unavailable (8ms)

  ● Semantic Search › falls back to substring search when Redis unavailable

    expect(received).toHaveLength(expected)

    Expected length: 2
    Received length: 0

      42 |   const results = await searchProducts('election', { redisDown: true })
      43 |   expect(results).toHaveLength(2)
```
**Why this is the intended failure:** `searchProducts` currently has no fallback path —
it returns `[]` when the Redis health check fails, instead of degrading to substring
search. This is the exact bug the journey targets, not a setup or syntax issue.

**Checkpoint commit (if repo is under Git):** `test: add reproducer for redis fallback search`
`a1b2c3d`

## Implementation
Added a `checkRedisHealth()` guard in `searchProducts()`; on failure, routes the query
through `substringSearch()` instead of the vector path.
- files touched: `src/lib/search.ts`

## GREEN Evidence
**Test target:** `npm test -- search.test.ts -t "falls back to substring search"`
```
PASS src/lib/search.test.ts
  Semantic Search
    ✓ returns relevant markets for query (11ms)
    ✓ handles empty query gracefully (3ms)
    ✓ falls back to substring search when Redis unavailable (9ms)
```

**Checkpoint commit (if repo is under Git):** `fix: redis fallback search`
`d4e5f6a`

## Refactor
- Extracted the Redis-health guard into a shared `withRedisFallback()` helper so the
  same pattern can be reused by the recommendations endpoint later.
- Reran full `search.test.ts` suite — still green after the extraction.

**Checkpoint commit (if repo is under Git):** `refactor: clean up after redis fallback search implementation`
`7g8h9i0`

## Coverage
**Command:** `npm run test:coverage`
**Result:** lines 87% / branches 82% / functions 90% / statements 88% — all above the
80% threshold.

## Outstanding Test Cases
- "sorts results by similarity score" is not covered by this cycle — substring-search
  results have no similarity score to sort by. Tracked as a separate journey/cycle for
  the vector-search-healthy path.
