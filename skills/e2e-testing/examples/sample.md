# E2E Test Report

**Date:** 2026-07-14 09:42
**Duration:** 3m 12s
**Status:** FAILING

## Summary
- Total: 48 | Passed: 45 (93.8%) | Failed: 2 | Flaky: 1 | Skipped: 0

## Failed Tests

### should search by keyword
**File:** `tests/e2e/features/search.spec.ts:12`
**Error:** Timeout 10000ms exceeded waiting for locator('[data-testid="item-card"]').first() to contain text `/test/i`
**Screenshot:** artifacts/search-keyword-failed.png
**Recommended Fix:** Search API now returns results sorted by relevance instead of recency — the first card
no longer reliably contains the query term. Assert on `itemCards` as a set (`toContainText` over the whole
locator) instead of `.first()`, or sort-agnostic: filter for any card containing the term.

### should handle no results
**File:** `tests/e2e/features/search.spec.ts:29`
**Error:** expect(locator).toBeVisible() failed — `[data-testid="no-results"]` not found in DOM
**Screenshot:** artifacts/no-results-failed.png
**Recommended Fix:** Empty-state markup was renamed to `data-testid="empty-state"` in the last frontend PR
(#482). Update the locator; this is a selector drift issue, not app behavior — confirm with a quick manual
check before assuming a real regression.

## Flaky Tests

### wallet connection
**File:** `tests/e2e/features/wallet.spec.ts:8`
**Retries:** passed on retry 2/2
**Note:** `window.ethereum` mock occasionally isn't installed before the page's own init script reads it —
race between `context.addInitScript` registration and first navigation. Not failing the build, but tracked as
Issue #501 for a proper fix (register the init script in a `beforeEach` that runs before any `page.goto`).

## Artifacts
- HTML Report: playwright-report/index.html
- Screenshots: artifacts/*.png
- Videos: artifacts/videos/*.webm
- Traces: artifacts/*.zip
