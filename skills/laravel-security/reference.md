# Laravel Security — Reference

Deeper material that doesn't fit in the SKILL.md workflow core: full config option
tables, decision tables, edge cases, and failure modes seen in real Laravel apps.
Read this when SKILL.md's guidance isn't specific enough for the situation in front
of you, or when running a formal review against `template.md`.

## Session & Cookie Config (`config/session.php`)

| Key | Recommended | Why |
|---|---|---|
| `driver` | `redis` or `database` in production | `file`/`array` don't survive multi-server deploys |
| `lifetime` | 120 (minutes) for normal apps, 15-30 for high-risk (banking/admin) | shorter window if a session token leaks |
| `expire_on_close` | `true` for shared/kiosk-style access | prevents session survival past browser close |
| `encrypt` | `true` | encrypts the session cookie payload at rest |
| `http_only` | `true` (default) | blocks JS access to the session cookie — never disable |
| `same_site` | `lax` default, `strict` for high-risk flows (password reset, payments, admin) | `strict` breaks cross-site GET navigation into the app (e.g. email links) — test before flipping globally |
| `secure` | `true` in production (`SESSION_SECURE_COOKIE`) | cookie never sent over plain HTTP |
| `partitioned` | `true` if embedding the app in third-party iframes under CHIPS-enforcing browsers | otherwise leave `false` |

**Edge case:** `same_site=strict` combined with password-reset emails breaks the flow —
the reset link is a cross-site top-level navigation and the session cookie won't be
sent, so the user appears logged out on the reset page. Use `lax` for the reset routes
specifically (route-level session config isn't native; simplest fix is `lax` globally
with `strict` only enforced by re-authentication prompts on sensitive actions).

## Sanctum vs Passport — decision table

| Situation | Use |
|---|---|
| First-party SPA + Laravel backend, same top-level domain | Sanctum (SPA cookie auth) |
| Mobile app or third-party API consumers | Sanctum personal access tokens |
| You need full OAuth2 (authorization code, client credentials, third-party clients) | Passport |
| Need scoped, revocable API tokens with abilities | Sanctum (`createToken('name', ['ability'])`) |
| Building an OAuth provider for external apps to integrate with | Passport |

**Edge case:** Sanctum's SPA auth requires the SPA and API to share the same top-level
domain (subdomains OK, e.g. `app.example.com` + `api.example.com`) because it relies on
cookies + `SANCTUM_STATEFUL_DOMAINS`. Cross-domain SPAs (different eTLD+1) cannot use
SPA-mode Sanctum — fall back to token auth (`Authorization: Bearer`) with CORS configured
per below.

## CORS — full `config/cors.php` reference

| Key | Guidance |
|---|---|
| `paths` | List every path prefix that needs CORS; don't blanket `*` unless the whole app is an API |
| `allowed_methods` | Enumerate explicitly; avoid `['*']` on authenticated routes |
| `allowed_origins` | Never `['*']` when `supports_credentials => true` — browsers reject wildcard+credentials combos, but treat this as a hard security rule, not just a browser quirk |
| `allowed_origins_patterns` | Use regex only for genuinely dynamic subdomains (e.g. per-tenant `https://{tenant}.app.com`); validate the pattern can't match attacker-controlled domains |
| `allowed_headers` | Enumerate; `['*']` is acceptable for public read-only APIs, not for authenticated ones |
| `exposed_headers` | Only expose headers the frontend actually reads (e.g. pagination `X-Total-Count`) |
| `max_age` | 0 forces preflight every request (safe default); raise only for high-traffic public APIs after confirming header stability |
| `supports_credentials` | `true` only if cookies/Authorization headers must cross origins; forces `allowed_origins` to be an explicit list |

## File Upload — beyond MIME/size checks

- **MIME sniffing bypass**: browsers report `Content-Type` from the client, which is
  spoofable. Laravel's `mimes:`/`mimetypes:` rules inspect the file's actual bytes via
  Symfony's Mime component, which is safer — but for anything executable-adjacent
  (SVG, HTML, PDF with embedded JS) validate the file's true type server-side, not just
  the extension.
- **SVG uploads are XSS vectors**: SVG can embed `<script>`. If SVGs must be accepted,
  sanitize with a dedicated library (strip `<script>`, `on*` attributes, external
  refs) before storage, or rasterize on ingest.
- **Zip bombs / decompression**: if the app unzips uploads, cap extracted size and
  file count before writing to disk.
- **Malware scanning**: for user-facing file sharing (not just internal admin
  uploads), queue a ClamAV (or vendor API) scan job before the file becomes
  downloadable by other users; keep it quarantined until the scan clears.
- **Filename handling**: never use the client-supplied filename for the stored path —
  generate a UUID/hash filename and keep the original name only as metadata, to avoid
  path traversal (`../../etc/passwd`) and overwrite collisions.
- **Public disk exposure**: `Storage::disk('public')` + `storage:link` makes files
  directly URL-accessible with no auth check. Anything requiring authorization to view
  must be served through a controller (`Storage::disk('local')->response()`) with a
  policy check, not the public disk.

## Rate Limiting — edge cases

- **Store choice matters**: the default `cache` driver for `RateLimiter` must be a
  shared store (`redis`, `memcached`, `database`) in any multi-server deployment.
  `array`/`file` cache drivers rate-limit per-instance, which is not a real limit
  behind a load balancer.
- **Keying by IP alone** breaks for users behind NAT/corporate proxies (shared IP)
  and is trivially bypassed by IP rotation. Combine IP + account identifier (see the
  login limiter pattern in SKILL.md) and consider keying by a device fingerprint or
  session ID for unauthenticated abuse (registration, OTP requests).
- **Distributed brute-force**: a single-IP-keyed limiter doesn't stop credential
  stuffing spread across many IPs. Pair rate limiting with account lockout after N
  failed attempts (`Cache::increment` on a per-account key) and consider a CAPTCHA
  trigger after repeated failures.
- **429 responses leak nothing extra**: don't include remaining-attempt counts or
  lockout timing in error bodies for auth endpoints — it aids enumeration/timing
  attacks.

## Encrypted Attributes — caveats

- Encrypted columns (`'field' => 'encrypted'`) cannot be queried with `WHERE field =`
  or indexed meaningfully — encryption is non-deterministic (random IV per write). If
  you need to look up by an encrypted value (e.g. an API token), store a separate
  deterministic hash column (`hash('sha256', $token)`) for lookups and keep the
  encrypted column only for display/decryption needs.
- Key rotation: `APP_KEY` rotation invalidates all previously encrypted data unless
  you decrypt-with-old/re-encrypt-with-new during rotation. Plan a migration step, not
  a config swap, when rotating `APP_KEY` on an app with encrypted columns.

## Webhooks — signature verification pattern

Inbound webhooks (Stripe, GitHub, etc.) are unauthenticated HTTP endpoints by
necessity — the provider can't send a session cookie. Verify the payload signature,
not just "is this JSON shaped right":

```php
final class VerifyStripeWebhook
{
    public function handle(Request $request, \Closure $next): Response
    {
        try {
            Webhook::constructEvent(
                $request->getContent(),
                $request->header('Stripe-Signature'),
                config('services.stripe.webhook_secret'),
            );
        } catch (SignatureVerificationException) {
            abort(400, 'Invalid signature');
        }

        return $next($request);
    }
}
```

- Exempt webhook routes from CSRF (they're not browser-originated) but never exempt
  them from signature verification — that's the actual auth boundary.
- Reject requests with a stale timestamp (most providers include one) to block replay
  of a captured payload.

## Queue Jobs — PII in payloads

Job payloads are serialized to the queue backend (Redis/DB) and may sit there
un-encrypted, get logged on failure, or land in Horizon's UI. Don't pass full model
instances with sensitive attributes or raw PII as job constructor args if the job
might fail and get inspected — pass IDs and re-fetch inside `handle()`, and mark
`shouldBeEncrypted` (`Illuminate\Contracts\Queue\ShouldBeEncrypted`) for jobs that
must carry sensitive data directly.

## Debug/Admin Tooling Exposure

- **Telescope / Horizon / Nova**: these ship with their own auth gates
  (`Telescope::auth`, `Horizon::auth`) that default to `local` environment only or an
  email allowlist — verify the gate is actually restrictive in production, not left at
  the scaffolded `return true` from local development.
- **`APP_DEBUG=true` in production** leaks stack traces, env values, and query
  bindings via Ignition's error pages — treat any production sighting of a debug page
  as an incident, not just a config bug, and rotate any secrets that appeared in the
  trace.

## Livewire-specific notes (if applicable)

- Public properties are client-visible and can be tampered with between requests —
  never trust a Livewire property value for authorization decisions without
  re-checking server-side (e.g. don't store a `$price` public property and trust it on
  `checkout()`; re-derive from the DB).
- `wire:model` on sensitive fields (passwords, tokens) round-trips the value on every
  update unless `.lazy`/`.defer` + explicit exclusion is used — avoid binding secrets
  directly.

## Failure-mode checklist (fast pre-deploy scan)

- [ ] `APP_DEBUG=false`, `APP_ENV=production`
- [ ] `composer audit` clean (or documented exceptions with a follow-up date)
- [ ] No wildcard `allowed_origins` with `supports_credentials: true`
- [ ] No public disk storage for anything requiring authorization
- [ ] Telescope/Horizon/Nova auth gates verified restrictive, not scaffolded defaults
- [ ] Rate limiter store is shared (redis/database), not array/file
- [ ] All webhook routes verify provider signatures
- [ ] `APP_KEY` present and not the Laravel installer's example value
