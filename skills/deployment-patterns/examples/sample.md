# Deployment Plan: orders-api

**Date:** 2026-07-14
**Owner:** priya
**Target environment:** production (via staging)

## 1. Overview

`orders-api` (Node/Fastify) is shipping a change that moves order-total
calculation from the client to the server, plus a new `discounts` column on
the `orders` table. This is a backend-only behavior change with a schema
addition, so the risk is a subtle pricing bug reaching real checkouts —
worth a slow, observed rollout rather than a straight rolling deploy.

## 2. Deployment Strategy

**Chosen strategy:** Canary

**Rationale:**
Orders-api handles enough steady daytime traffic (~40 req/s) that 5% is a
meaningful sample within minutes. The change is backward-compatible (new
column is nullable, old code path still works), so canary and v1 can run
side by side safely. Blue-green would be overkill for a non-critical-path
config-only... this isn't config-only, it changes pricing math, so full
blue-green's atomic-cutover safety isn't needed — canary's graduated
exposure catches a bad pricing bug on 5% of orders instead of 100%.

**Rollout plan:**
- [ ] Deploy v2 to 5% of traffic, hold 20 min, watch `order_total_mismatch`
      metric (compares client-computed vs server-computed total) and error rate
- [ ] If mismatch rate stays at 0 and error rate flat: move to 25%, hold 20 min
- [ ] If still clean: 100%
- [ ] If mismatch rate > 0 at any stage: halt, drop canary to 0%, page on-call

## 3. Containerization

**Base image:** node:22-alpine (pinned)
**Dockerfile location:** `services/orders-api/Dockerfile`
**Build stages:** deps → build → runner (standard 3-stage Node pattern)

- [x] Multi-stage build minimizes final image size
- [x] Runs as non-root user (`appuser`, uid 1001)
- [x] HEALTHCHECK instruction present
- [x] `.dockerignore` excludes node_modules/.git/tests/secrets
- [x] No secrets baked into image layers (DB creds injected at runtime)

## 4. CI/CD Pipeline

**Trigger:** push to main
**Pipeline stages:** lint → typecheck → test → build → deploy staging → smoke test → canary deploy prod
**Pipeline file:** `.github/workflows/deploy-orders-api.yml`

- [x] Tests run and must pass before build
- [x] Build artifact tagged with commit SHA
- [x] Staging deploy happens before production
- [x] Smoke tests (create order, fetch order, verify total) run against staging

## 5. Health Checks

**Endpoint(s):** `GET /health`, `GET /health/detailed`

| Check | Path | Verifies | Failure action |
|---|---|---|---|
| Liveness | `/health` | process responsive | restart container |
| Readiness | `/health/detailed` | Postgres + Redis reachable | remove from LB rotation |

- [x] Liveness/readiness probes configured (startupProbe allows 60s cold start for connection pool warmup)
- [x] Health endpoint requires no auth but returns only status/latency, no connection strings

## 6. Environment Configuration

**Config source:** env vars, validated at startup via `envSchema.parse()`
**New/changed variables this deploy:** `DISCOUNTS_FEATURE_FLAG=false` (new, defaults off — server-side total calc ships dark until canary completes)

- [x] All config validated at startup
- [x] No secrets committed
- [x] Staging uses `DISCOUNTS_FEATURE_FLAG=true` to exercise the new path pre-prod

## 7. Rollback Plan

**Rollback method:** `kubectl rollout undo deployment/orders-api` (canary weight is also a faster lever — drop to 0% before a full rollback if the issue is isolated to the canary pods)
**Rollback trigger criteria:** `order_total_mismatch` > 0, or error rate > 1% for 5 min

- [x] Previous image (tagged with prior commit SHA) still in registry
- [x] `discounts` column is additive/nullable — no down-migration needed to roll back code
- [x] `DISCOUNTS_FEATURE_FLAG` can disable the new calc path without a redeploy
- [x] Rollback rehearsed in staging by killing the canary pods and confirming traffic drains to v1

## 8. Production Readiness Checklist

### Application
- [x] All tests pass (unit, integration, E2E — including a pricing-parity test comparing old/new calc on 500 historical orders)
- [x] No hardcoded secrets in code or config files
- [x] Logging is structured (JSON), order totals logged without customer PII

### Monitoring
- [x] `order_total_mismatch` metric added and dashboarded
- [x] Alert configured: mismatch > 0 pages on-call immediately (not batched)
- [x] Uptime monitoring on `/health` unchanged from prior deploys

### Security
- [x] Dependencies scanned (no new CVEs introduced by this change)
- [x] No new public endpoints added

## 9. Sign-off

- [x] Rollback plan reviewed by @jordan (on-call lead)
- [x] Deploy window agreed: 2026-07-15, 10:00 PT (low-traffic window, full afternoon to watch canary)
- [x] On-call (@jordan) aware of deploy and the mismatch-metric page
