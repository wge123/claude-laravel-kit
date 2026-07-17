<!--
TEMPLATE: Deployment Plan
Fill-in skeleton for the primary output of the deployment-patterns skill: a
concrete, reviewable deployment plan for one application/service. Delete any
section that's genuinely not applicable (e.g. no database) rather than
leaving it blank — an empty section reads as "forgot to check" not "N/A".

Each [BRACKETED] slot is a placeholder. Inline HTML comments explain how to
fill it. Remove the comments in the final artifact; keep the checkboxes.
-->

# Deployment Plan: [SERVICE/APP NAME]

**Date:** [YYYY-MM-DD]
**Owner:** [who's driving this deploy]
**Target environment:** [staging / production / both]

## 1. Overview

<!-- 2-4 sentences: what is being deployed, why now (new service? feature?
routine release? infra migration?), and what changed since the last deploy
that raises risk (schema change, new dependency, config change). -->

[One-paragraph summary.]

## 2. Deployment Strategy

**Chosen strategy:** [Rolling / Blue-Green / Canary]

**Rationale:**
<!-- Tie the choice to concrete constraints: downtime tolerance, infra
budget (blue-green needs 2x capacity), traffic volume (canary needs enough
traffic to get signal), and whether the change is backward-compatible
(rolling requires old+new versions to coexist). See reference.md's
decision table if the choice isn't obvious. -->
[Why this strategy fits this deploy.]

**Rollout plan:**
<!-- Concrete steps/percentages/timing, not the generic pattern from
SKILL.md. E.g. for canary: "5% for 15min, watch error rate + p99 latency,
then 50% for 30min, then 100%." -->
- [ ] [Step 1]
- [ ] [Step 2]
- [ ] [Step 3]

## 3. Containerization

**Base image:** [e.g. node:22-alpine — pinned, not :latest]
**Dockerfile location:** [path]
**Build stages:** [deps → build → runner, or link to the Dockerfile]

- [ ] Multi-stage build minimizes final image size
- [ ] Runs as non-root user
- [ ] HEALTHCHECK instruction present
- [ ] `.dockerignore` excludes node_modules/.git/tests/secrets
- [ ] No secrets baked into image layers

## 4. CI/CD Pipeline

**Trigger:** [push to main / PR / tag]
**Pipeline stages:** [lint → typecheck → test → build → deploy staging → smoke test → deploy prod]
**Pipeline file:** [path, e.g. .github/workflows/deploy.yml]

- [ ] Tests run and must pass before build
- [ ] Build artifact is tagged with commit SHA (not `latest`)
- [ ] Staging deploy happens before production
- [ ] Smoke tests run against staging before promoting to prod

## 5. Health Checks

**Endpoint(s):** [e.g. GET /health, GET /health/detailed]

<!-- List what each check verifies. A liveness check should be cheap
(process is up); a readiness check should verify dependencies (DB, cache,
downstream APIs) are reachable. -->

| Check | Path | Verifies | Failure action |
|---|---|---|---|
| Liveness | [/health] | [process responsive] | [restart container] |
| Readiness | [/health/ready] | [DB, cache, deps reachable] | [remove from LB rotation] |

- [ ] Liveness/readiness probes configured with sane timing (see reference.md for probe tuning)
- [ ] Health endpoint does not leak sensitive internals to unauthenticated callers

## 6. Environment Configuration

**Config source:** [env vars / secrets manager / both]
**New/changed variables this deploy:** [list, or "none"]

- [ ] All config validated at startup (fail fast on missing/malformed vars)
- [ ] No secrets committed to code or config files
- [ ] Environment-specific values (staging vs prod) documented

## 7. Rollback Plan

**Rollback method:** [platform-specific command — see reference.md]
**Rollback trigger criteria:** [e.g. error rate > 1% for 5min, p99 latency > 2x baseline]

- [ ] Previous image/artifact is available and tagged
- [ ] Database migrations are backward-compatible (or a down-migration exists)
- [ ] Feature flags can disable new behavior without a redeploy
- [ ] Rollback has been tested in staging

## 8. Production Readiness Checklist

<!-- Copy the relevant subset from SKILL.md's Production Readiness
Checklist. Only include categories relevant to this deploy — a config-only
change doesn't need the full Docker checklist re-verified. -->

### Application
- [ ] All tests pass (unit, integration, E2E)
- [ ] No hardcoded secrets in code or config files
- [ ] Logging is structured and contains no PII

### Monitoring
- [ ] Metrics exported (request rate, latency, errors)
- [ ] Alerts configured for error rate spikes
- [ ] Uptime monitoring on health endpoint

### Security
- [ ] Dependencies scanned for CVEs
- [ ] Rate limiting enabled on public endpoints

## 9. Sign-off

- [ ] Rollback plan reviewed by [reviewer]
- [ ] Deploy window agreed: [date/time]
- [ ] On-call aware of deploy: [name]
