# Security Review — Reference

Deeper material that doesn't fit in the SKILL.md workflow core: vulnerability classes
SKILL.md's 10-category checklist doesn't cover at all, full config option tables, and
edge cases in categories it does cover. Read this when SKILL.md's checklist item isn't
specific enough for the code in front of you, or when running a formal review against
`template.md`.

For Solana/web3-specific findings, use `references/blockchain-security.md` instead —
this file is web2/generic.

## Vulnerability classes not in the SKILL.md checklist

SKILL.md's 10 sections cover the OWASP-classic set (secrets, input validation, SQLi,
authn/authz, XSS, CSRF, rate limiting, data exposure, dependencies, blockchain). These
show up just as often in review and have no dedicated section there:

### SSRF (Server-Side Request Forgery)

Any endpoint that fetches a URL supplied (directly or indirectly) by the user —
webhook registration, "import from URL", image proxy, PDF-from-URL, link preview —
can be pointed at internal infrastructure (`http://169.254.169.254/latest/meta-data/`
for cloud metadata, `http://localhost:6379` for internal Redis, RFC1918 ranges).

```typescript
// FAIL: fetches whatever URL the user provides, including internal addresses
const res = await fetch(userSuppliedUrl)

// PASS: resolve, then reject private/link-local/loopback ranges before fetching
import { isIP } from 'node:net'
const { hostname } = new URL(userSuppliedUrl)
const addr = await dns.promises.lookup(hostname)
if (isPrivateOrLoopback(addr.address)) {
  throw new Error('URL resolves to a disallowed address')
}
```

- Validate the *resolved* IP, not just the hostname string — DNS rebinding attacks
  change the IP between check and fetch. Where possible, fetch once and reuse the
  resolved connection rather than re-resolving.
- Block redirects to disallowed ranges too (`fetch` follows redirects by default;
  set `redirect: 'manual'` and re-validate each hop).

### IDOR (Insecure Direct Object Reference)

Authorization checks that verify "is this user logged in" but not "does this user own
*this specific* resource ID" — the classic `/api/orders/1234` where changing the ID
returns someone else's order.

```typescript
// FAIL: any authenticated user can read any order by guessing/incrementing the ID
export async function getOrder(orderId: string) {
  return db.orders.findUnique({ where: { id: orderId } })
}

// PASS: scope the query to the requester, don't filter after fetching
export async function getOrder(orderId: string, requesterId: string) {
  return db.orders.findUnique({
    where: { id: orderId, userId: requesterId }
  })
}
```

- This is the single most common finding in API code review — check every endpoint
  that takes an ID path/query param, not just the ones that "feel" sensitive.
  Sequential/UUID IDs are equally vulnerable if the ownership filter is missing.
- Object-level checks apply to every ORM/query, but the same bug shows up on file
  storage keys, S3 object paths, and GraphQL node IDs.

### Path Traversal

User-controlled filenames/paths used to build a filesystem path without normalization
let `../../` sequences (or absolute paths, or null bytes) escape the intended directory.

```typescript
// FAIL: filename comes straight from the request
const filePath = path.join(UPLOAD_DIR, req.query.filename)

// PASS: strip directory components, reject anything that resolves outside the base dir
const safeName = path.basename(req.query.filename)
const filePath = path.join(UPLOAD_DIR, safeName)
if (!filePath.startsWith(path.resolve(UPLOAD_DIR))) {
  throw new Error('Invalid path')
}
```

- Never trust the client-supplied filename for the stored path at all if you can avoid
  it — generate a UUID/hash filename and keep the original only as display metadata.

### Insecure Deserialization

`JSON.parse` on trusted-shape data is fine; danger is class-based/prototype-preserving
deserializers (`node-serialize`, unpickling equivalents, YAML `load` instead of
`safeLoad`) fed attacker-controlled bytes, which can achieve RCE.

- Prefer plain JSON for anything crossing a trust boundary.
- If a library offers both a "safe" and "unsafe" load function (`yaml.load` vs
  `yaml.safeLoad`, `pickle.load` vs a schema-validated alternative), the unsafe variant
  on user input is a Critical finding, not a style nit.

### Prototype Pollution

Deep-merge/assign utilities (and some older lodash versions) that don't guard against
`__proto__`, `constructor`, or `prototype` keys let attacker JSON pollute
`Object.prototype`, which can flip unrelated boolean checks app-wide.

```typescript
// FAIL: recursive merge with no key filtering
function merge(target, source) {
  for (const key in source) {
    if (typeof source[key] === 'object') merge(target[key] ??= {}, source[key])
    else target[key] = source[key]
  }
}
merge({}, JSON.parse(userInput)) // {"__proto__": {"isAdmin": true}}

// PASS: reject dangerous keys explicitly, or use a library with pollution guards
const DANGEROUS_KEYS = new Set(['__proto__', 'constructor', 'prototype'])
for (const key in source) {
  if (DANGEROUS_KEYS.has(key)) continue
  // ...
}
```

- Flag any hand-rolled recursive merge/clone touching untrusted JSON. Prefer
  `structuredClone` (no prototype-chain traversal) or a maintained library with a CVE
  history you've checked.

### SSTI (Server-Side Template Injection)

Templating engines (Handlebars, EJS, Nunjucks) that render a template *string* built
from user input (not just template *variables*) can execute arbitrary code — distinct
from XSS, which is client-side rendering of user content.

```typescript
// FAIL: user input becomes part of the template source, not just a variable
const rendered = ejs.render(`Hello ${userName}`, {})

// PASS: user input is only ever a variable, never concatenated into template source
const rendered = ejs.render('Hello <%= name %>', { name: userName })
```

### JWT-Specific Pitfalls

- **Algorithm confusion**: if the verifier accepts `alg: none` or lets the token
  specify its own algorithm without pinning it server-side, an attacker can forge a
  token by switching from RS256 (asymmetric) to HS256 and signing with the public key
  as an HMAC secret. Always pin the expected algorithm in the verify call
  (`jwt.verify(token, key, { algorithms: ['RS256'] })`), never read it from the token.
- **No expiry / long expiry**: a JWT with no `exp` or a multi-month expiry is a
  standing credential with no revocation path (JWTs are stateless by design). Keep
  access tokens short-lived (minutes-hours) and use a separate, revocable refresh
  token if long sessions are needed.
- **Sensitive data in the payload**: JWT payloads are base64, not encrypted — anyone
  holding the token can read the claims. Don't put PII, roles used for authorization
  bypass, or secrets in the payload; treat it as visible, tamper-evident, not
  tamper-*proof*-of-confidentiality.

### GraphQL-Specific Checks (if applicable)

- **Introspection enabled in production**: exposes the full schema (including
  internal/admin fields) to anyone who queries it. Disable introspection outside
  development unless the API is intentionally public.
- **Query depth/complexity limits**: a single deeply nested or aliased query can fan
  out into thousands of resolver calls (a DoS vector distinct from HTTP rate
  limiting). Use a depth limiter or cost-analysis library.
- **Field-level authorization**: REST-style "check auth in the route handler" doesn't
  map cleanly to GraphQL, where one query can touch many resolvers. Verify
  authorization is enforced per-field/per-resolver, not just at the top-level query.

### WebSocket-Specific Checks (if applicable)

- Origin validation on the upgrade handshake (WebSockets aren't subject to
  same-origin/CORS the way `fetch` is) — verify the `Origin` header server-side.
- Auth token passed once at connection time still needs re-validation for
  long-lived connections if the underlying session can be revoked — a closed/banned
  account shouldn't keep receiving messages over an already-open socket.

## Severity rubric (apply consistently across findings)

| Severity | Bar | Example |
|---|---|---|
| Critical | Exploitable now, direct data/account/secret compromise, no special access needed | Missing auth check on an admin-delete endpoint; hardcoded prod API key in a committed file |
| High | Exploitable with modest effort or specific (but plausible) conditions | IDOR requiring a guessable sequential ID; SSRF requiring the attacker to control an "import from URL" field |
| Medium | Defense-in-depth gap — not independently exploitable but weakens a real control | Missing rate limit on a login endpoint that already has account lockout; CSP present but allows `unsafe-inline` |
| Low | Hardening/best-practice, no direct path to compromise | Dependency with a low-severity advisory and no known exploit; verbose (but non-sensitive) log line |
| Info | Observation only, no action required | Noting that RLS is correctly scoped, recorded for audit trail |

**Judgment call, not a formula**: a technically "Critical-class" bug (e.g. IDOR) can be
downgraded if a compensating control genuinely closes the gap (see the signed-URL
example in `examples/sample.md`, where the signature itself scopes access even though
the code has no separate ownership check) — state the downgrade rationale explicitly
in the Notes column rather than silently picking a lower severity.

## Common false positives (don't flag these)

- **React's default JSX text rendering** (`{userContent}`) is auto-escaped — this is
  not an XSS finding. Only `dangerouslySetInnerHTML` and direct DOM manipulation
  (`innerHTML =`) bypass the escaping and warrant a check for sanitization.
- **Parameterized query builders / ORMs used correctly** (Prisma, Supabase's
  `.eq()`/`.select()`, Drizzle) are not SQL-injectable even though they build SQL
  internally — don't flag `db.users.findMany({ where: { email } })` as SQLi just
  because it "contains user input near a query." Only raw/templated SQL strings need
  scrutiny.
- **`NODE_ENV`/`NEXT_PUBLIC_*` env vars** are intentionally exposed to the client —
  don't flag a `NEXT_PUBLIC_` (or Vite `VITE_`) prefixed variable as a "hardcoded
  secret leak" unless it's actually secret-shaped (API key, not a feature flag or
  public URL). The prefix is the developer declaring "this is meant to ship to the
  browser."
- **`npm audit` findings in devDependencies-only packages** (test runners, build
  tools) that never ship to production are lower urgency than the same CVE in a
  runtime dependency — note the distinction in Notes rather than treating every
  audit line as equally blocking.

## Security Headers — fuller reference

| Header | Recommended value | Why |
|---|---|---|
| `Content-Security-Policy` | `default-src 'self'; script-src 'self'; ...` scoped as tight as the app allows | primary XSS/injection mitigation; avoid `unsafe-inline`/`unsafe-eval` where the framework allows nonces/hashes instead |
| `Strict-Transport-Security` | `max-age=63072000; includeSubDomains; preload` | forces HTTPS on repeat visits; only set once HTTPS is fully verified everywhere (subdomains too) — misconfiguration locks out HTTP fallback |
| `X-Frame-Options` | `DENY` or `SAMEORIGIN` | clickjacking protection; redundant with `frame-ancestors` in CSP but keep both for older browser coverage |
| `X-Content-Type-Options` | `nosniff` | stops browsers MIME-sniffing responses into an executable type |
| `Referrer-Policy` | `strict-origin-when-cross-origin` | avoids leaking full URLs (which may carry tokens/IDs) to third-party destinations |
| `Permissions-Policy` | disable unused browser features (`camera=(), microphone=(), geolocation=()`) | reduces attack surface even if XSS is achieved elsewhere |

## CORS — fuller reference

| Setting | Guidance |
|---|---|
| `Access-Control-Allow-Origin` | never `*` when the endpoint reads cookies/`Authorization` headers — browsers reject wildcard+credentials, but treat it as a hard rule, not a browser quirk to route around |
| `Access-Control-Allow-Credentials` | `true` only if cookies/auth headers must cross origins; forces an explicit origin allowlist, not a wildcard |
| Dynamic origin reflection | if the allowlist is "reflect whatever `Origin` header the request sent," verify there's a real allowlist check behind it — naive reflection is equivalent to `*` with extra steps |
| Preflight caching (`Access-Control-Max-Age`) | fine to raise for stable, low-risk endpoints; keep low (or 0) while headers/methods are still changing |

## Dependency Security — beyond `npm audit`

- **Lockfile drift**: `npm audit` reads the lockfile, not `package.json` — a clean
  audit with a stale/uncommitted lockfile gives false confidence. Verify the lockfile
  is committed and matches what CI actually installs (`npm ci`, not `npm install`).
- **Typosquatting**: a newly-added dependency with a name one character off a popular
  package (`reqeust` vs `request`) is a supply-chain red flag — check the npm page's
  publish history and download count for anything unfamiliar added in the diff.
- **Postinstall scripts**: a new dependency (or transitive dependency) with a
  `postinstall` script runs arbitrary code at `npm install` time, before any of your
  own code executes. Worth a second look on anything added by a transitive bump, not
  just direct dependencies.
- **Pinning vs ranges**: `^`/`~` ranges auto-pull patch/minor updates on next install,
  which is good for security patches but means the lockfile — not `package.json` — is
  the actual source of truth for what's running. `npm audit fix` alone doesn't help if
  the lockfile isn't regenerated and committed.

## Failure-mode checklist (fast pre-deploy scan)

- [ ] No `alg: none` or client-specified algorithm accepted in JWT verification
- [ ] No user-controlled URL passed to `fetch`/`axios`/similar without private-IP
      range validation (SSRF)
- [ ] Every `findUnique`/`findFirst`-by-ID endpoint also filters by requester
      ownership, not just existence (IDOR)
- [ ] GraphQL introspection disabled in production (if GraphQL is in use)
- [ ] `npm ci` (not `npm install`) used in CI/CD for reproducible, lockfile-honest
      builds
- [ ] CSP has no blanket `unsafe-inline`/`unsafe-eval` without a documented reason
- [ ] `Access-Control-Allow-Origin` is never `*` alongside `Allow-Credentials: true`
