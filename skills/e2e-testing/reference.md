# E2E Testing Reference

Deeper material that doesn't belong in the SKILL.md workflow core: decision tables, full flag lists, and
failure-mode diagnostics. Read this when SKILL.md's pattern doesn't cover the situation in front of you.

## Locator Strategy Priority

Pick the first one that applies — don't reach for CSS/XPath until the top three are unavailable.

| Priority | Locator | Use when | Avoid because |
|---|---|---|---|
| 1 | `page.getByTestId('...')` (`data-testid`) | App has test ids | — this is the default |
| 2 | `page.getByRole('button', { name: '...' })` | Semantic HTML/ARIA present | — also doubles as an a11y check |
| 3 | `page.getByLabel('...')` / `getByPlaceholder('...')` | Form fields | Label text churns with copy edits |
| 4 | `page.getByText('...')` | One-off content assertions, not interaction targets | Breaks on copy changes, matches too broadly |
| 5 | `page.locator('.css-class')` | Legacy app, no test ids, no ARIA | Breaks on style refactors, brittle |
| 6 | `page.locator('xpath=...')` | Never, unless embedding library gives no other hook | Unreadable, most brittle, slowest to debug |

Rule of thumb: if you're about to write a CSS class selector, stop and ask whether a `data-testid` can be added
to the component instead — it's a one-line change that pays for itself the first time the class name changes.

## Waiting Strategies

| Strategy | API | When |
|---|---|---|
| Auto-wait (default) | `locator.click()`, `.fill()`, etc. | Always prefer this — Playwright waits for actionable state automatically |
| Wait for element state | `locator.waitFor({ state: 'visible' \| 'attached' \| 'detached' \| 'hidden' })` | Element appears/disappears outside a normal action |
| Wait for network | `page.waitForResponse(urlOrPredicate)` / `page.waitForRequest(...)` | Assertion depends on a specific API call resolving |
| Wait for navigation | `page.waitForURL(pattern)` | SPA route change without full navigation |
| Wait for load state | `page.waitForLoadState('networkidle')` | Use sparingly — `networkidle` is a broad, sometimes slow signal; prefer a specific response wait |
| Wait for function | `page.waitForFunction(() => ...)` | Custom condition not covered by the above (e.g. a JS global flips) |
| Arbitrary timeout | `page.waitForTimeout(ms)` | **Never** in committed tests — masks the real race instead of fixing it |

## Authentication & Session Reuse

Don't log in through the UI in every test — it's slow and multiplies flakiness surface. Authenticate once,
save storage state, reuse it.

```typescript
// tests/global-setup.ts
import { chromium, type FullConfig } from '@playwright/test'

async function globalSetup(config: FullConfig) {
  const browser = await chromium.launch()
  const page = await browser.newPage()
  await page.goto(config.projects[0].use.baseURL + '/login')
  await page.locator('[data-testid="email"]').fill(process.env.TEST_USER_EMAIL!)
  await page.locator('[data-testid="password"]').fill(process.env.TEST_USER_PASSWORD!)
  await page.locator('[data-testid="submit"]').click()
  await page.waitForURL('**/dashboard')
  await page.context().storageState({ path: 'playwright/.auth/user.json' })
  await browser.close()
}

export default globalSetup
```

```typescript
// playwright.config.ts
export default defineConfig({
  globalSetup: require.resolve('./tests/global-setup'),
  use: { storageState: 'playwright/.auth/user.json' },
})
```

For multiple roles (admin vs regular user), run global setup per role into separate JSON files and select the
right one per-project via `projects: [{ name: 'admin', use: { storageState: 'playwright/.auth/admin.json' } }]`.

## Custom Fixtures (worker-scoped vs test-scoped)

```typescript
import { test as base } from '@playwright/test'
import { ItemsPage } from './pages/ItemsPage'

type Fixtures = { itemsPage: ItemsPage }

export const test = base.extend<Fixtures>({
  itemsPage: async ({ page }, use) => {
    const itemsPage = new ItemsPage(page)
    await itemsPage.goto()
    await use(itemsPage)
    // teardown runs here after the test
  },
})
```

- **Test-scoped fixture** (default): fresh instance per test. Use for page objects, per-test data.
- **Worker-scoped fixture** (`{ scope: 'worker' }`): shared across all tests in a worker process. Use for
  expensive setup that's safe to share (e.g. a DB connection pool) — never for anything that holds mutable
  state a test could leak into another test.

## Network Mocking / Interception

```typescript
// Stub a response entirely
await page.route('**/api/items', route =>
  route.fulfill({ status: 200, body: JSON.stringify({ items: [] }) })
)

// Modify a real response
await page.route('**/api/items', async route => {
  const response = await route.fetch()
  const json = await response.json()
  json.items.push({ id: 'injected', name: 'Test Item' })
  await route.fulfill({ response, body: JSON.stringify(json) })
})

// Simulate failure
await page.route('**/api/items', route => route.abort('failed'))

// Simulate slow network
await page.route('**/api/items', async route => {
  await new Promise(r => setTimeout(r, 3000))
  await route.continue()
})
```

Use mocking for: error-state UI (can't reliably trigger a 500 from the real backend), edge-case data shapes,
and cutting dependency on slow/flaky third-party APIs. Don't mock the primary happy path — that's what makes
E2E tests actually end-to-end.

## Visual Regression Testing

```typescript
await expect(page).toHaveScreenshot('dashboard.png', {
  maxDiffPixelRatio: 0.02,
  mask: [page.locator('[data-testid="timestamp"]')], // mask dynamic content
})
```

- First run generates the baseline (`--update-snapshots`); commit the baseline images.
- Mask or stub anything time-based, random, or user-specific (avatars, timestamps, live counters).
- Run on one browser/OS combination only (usually `chromium` on Linux) — cross-platform font rendering
  differences make multi-platform visual baselines unmaintainable.

## Accessibility Testing

```typescript
import AxeBuilder from '@axe-core/playwright'

test('no a11y violations on items page', async ({ page }) => {
  await page.goto('/items')
  const results = await new AxeBuilder({ page }).analyze()
  expect(results.violations).toEqual([])
})
```

Run this on key pages as a dedicated `a11y.spec.ts` suite rather than inline in every feature test — violations
should fail loudly and separately from functional regressions.

## Sharding & Parallelization in CI

```yaml
strategy:
  matrix:
    shard: [1/4, 2/4, 3/4, 4/4]
steps:
  - run: npx playwright test --shard=${{ matrix.shard }}
```

Merge blob reports from all shards for one HTML report:
```bash
npx playwright merge-reports --reporter=html ./all-blob-reports
```
Use `reporter: [['blob']]` in config when sharding, then merge post-hoc — a single `html` reporter across
shards will overwrite itself.

## Playwright CLI Flags Reference

| Flag | Purpose |
|---|---|
| `--headed` | Run with a visible browser window |
| `--debug` | Open Playwright Inspector, step through actions |
| `--ui` | Open UI mode (watch, time-travel debugging) |
| `--project=chromium` | Restrict to one configured project |
| `--grep=<pattern>` | Run only tests matching title regex |
| `--grep-invert=<pattern>` | Exclude matching tests |
| `--repeat-each=N` | Run each test N times (flake hunting) |
| `--retries=N` | Override config retry count |
| `--workers=N` | Override parallel worker count |
| `--shard=i/n` | Run shard `i` of `n` (CI parallelization across machines) |
| `--update-snapshots` | Regenerate visual-regression baselines |
| `--trace=on` | Force trace capture even on passing tests |
| `--reporter=list,html` | Override configured reporters |
| `--last-failed` | Re-run only tests that failed last run |
| `--only-changed` | Run only tests affected by changed files (git-aware) |

## Common Error Messages → Causes → Fixes

| Error | Likely cause | Fix |
|---|---|---|
| `Timeout 30000ms exceeded waiting for locator` | Element never appears, or `data-testid` typo, or app didn't render | Verify selector in Inspector (`--debug`); check the app actually reaches that state |
| `strict mode violation: locator resolved to N elements` | Selector matches multiple elements | Narrow with `.first()`, `.nth()`, or a more specific locator — but prefer fixing the ambiguity, not papering over it |
| `Element is not attached to the DOM` | Element was re-rendered/removed between lookup and action (React re-render race) | Re-locate right before acting; avoid holding a `Locator` across an `await` that triggers a re-render, or use auto-retrying locator actions instead of manual references |
| `net::ERR_CONNECTION_REFUSED` | `webServer` didn't start / wrong `baseURL` / dev server crashed | Check `webServer.command` runs standalone; increase `webServer.timeout` |
| Test passes locally, fails in CI only | Slower CI machine exposes a real race; different viewport/OS fonts; missing env var | Reproduce with `--workers=1 --retries=0` locally; diff env vars; check CI-only viewport config |
| `page.goto: net::ERR_ABORTED` | Navigation interrupted by another navigation (e.g. redirect race) | Wait for the redirect to settle (`waitForURL`) before asserting, or use `page.waitForNavigation()` around the trigger |
| Flaky only under `fullyParallel: true` | Tests share mutable state (same DB row, same account) | Give each test its own data/account; never assume test execution order |
| `Execution context was destroyed` | Full page navigation happened mid-evaluation | Split the navigation and the evaluation into separate `await` steps; don't `page.evaluate` across a `goto` |

## Cross-Browser Considerations

- WebKit's file input and clipboard permissions behave differently from Chromium — test those flows on all
  three engines, not just Chromium.
- Firefox is slower to start; if CI time matters, run the full matrix only on `main`/nightly and Chromium-only
  on PRs.
- Mobile emulation (`devices['Pixel 5']` etc.) changes viewport and touch event handling but still runs the
  desktop browser engine underneath — it is not a substitute for real device testing of gesture-heavy UI.
