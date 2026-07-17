# Deployment Patterns — Reference

Deeper material that doesn't need to be in the workflow-core SKILL.md every
time. Read the section you need; this file isn't meant to be read start to
finish.

## Deployment Strategy Decision Table

Use this when the choice among Rolling/Blue-Green/Canary isn't obvious.

| Factor | Rolling | Blue-Green | Canary |
|---|---|---|---|
| Downtime tolerance | Zero | Zero | Zero |
| Extra infra cost during deploy | None | 2x (both envs live) | Small (extra % of fleet) |
| Rollback speed | Slow (roll forward again) | Instant (flip traffic) | Fast (drop canary %) |
| Requires backward-compatible change | Yes (old+new coexist) | No (atomic cutover) | Yes (old+new coexist) |
| Needs traffic-splitting infra | No | No (router flip only) | Yes (LB/mesh with % routing) |
| Good for high-traffic validation | No | No | Yes (real traffic signal) |
| Typical use | Routine releases | Critical/regulated services | Risky changes, new algorithms, feature flags |

Rule of thumb: default to **rolling**. Escalate to **blue-green** when a
bad deploy would be costly to leave live even for the time it takes to roll
forward a fix. Escalate to **canary** when you have enough traffic volume to
get a statistically meaningful signal from 5% of it, and the change is risky
enough to want that signal before full rollout.

## Additional Multi-Stage Dockerfiles

### Go

```dockerfile
FROM golang:1.22-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /server ./cmd/server

FROM alpine:3.19 AS runner
RUN apk --no-cache add ca-certificates
RUN adduser -D -u 1001 appuser
USER appuser

COPY --from=builder /server /server

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://localhost:8080/health || exit 1
CMD ["/server"]
```

### Python/Django

```dockerfile
FROM python:3.12-slim AS builder
WORKDIR /app
RUN pip install --no-cache-dir uv
COPY requirements.txt .
RUN uv pip install --system --no-cache -r requirements.txt

FROM python:3.12-slim AS runner
WORKDIR /app

RUN useradd -r -u 1001 appuser
USER appuser

COPY --from=builder /usr/local/lib/python3.12/site-packages /usr/local/lib/python3.12/site-packages
COPY --from=builder /usr/local/bin /usr/local/bin
COPY . .

ENV PYTHONUNBUFFERED=1
EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=3s CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health/')" || exit 1
CMD ["gunicorn", "config.wsgi:application", "--bind", "0.0.0.0:8000", "--workers", "4"]
```

## CI/CD Platform Variants

SKILL.md shows the GitHub Actions version. Same stages, different syntax:

### GitLab CI

```yaml
stages: [test, build, deploy]

test:
  stage: test
  image: node:22-alpine
  script:
    - npm ci
    - npm run lint
    - npm run typecheck
    - npm test -- --coverage

build:
  stage: build
  image: docker:24
  services: [docker:24-dind]
  only: [main]
  script:
    - docker build -t $CI_REGISTRY_IMAGE:$CI_COMMIT_SHA .
    - docker push $CI_REGISTRY_IMAGE:$CI_COMMIT_SHA

deploy:
  stage: deploy
  only: [main]
  environment: production
  script:
    - kubectl set image deployment/app app=$CI_REGISTRY_IMAGE:$CI_COMMIT_SHA
```

### CircleCI

```yaml
version: 2.1
jobs:
  test:
    docker: [{ image: cimg/node:22.0 }]
    steps:
      - checkout
      - run: npm ci
      - run: npm run lint
      - run: npm test -- --coverage
  build-and-deploy:
    docker: [{ image: cimg/base:current }]
    steps:
      - checkout
      - setup_remote_docker
      - run: docker build -t app:$CIRCLE_SHA1 .
      - run: |
          if [ "$CIRCLE_BRANCH" = "main" ]; then
            docker push app:$CIRCLE_SHA1
          fi
workflows:
  build-test-deploy:
    jobs:
      - test
      - build-and-deploy: { requires: [test], filters: { branches: { only: main } } }
```

## Platform-Specific Rollback Commands

| Platform | Rollback command | Notes |
|---|---|---|
| Kubernetes | `kubectl rollout undo deployment/app` | Add `--to-revision=N` for a specific prior revision |
| Vercel | `vercel rollback [deployment-url]` | Instant — flips edge routing, no rebuild |
| Railway | `railway up --commit <previous-sha>` | Redeploys, not instant |
| Fly.io | `fly releases` then `fly deploy --image <prior-image>` | Or `fly apps releases rollback` |
| Heroku | `heroku rollback v<N>` | Instant on the dyno layer |
| AWS ECS/Fargate | `aws ecs update-service --service <svc> --task-definition <prior-task-def-arn>` | Requires prior task def revision to still exist |
| Docker Swarm | `docker service update --rollback <service>` | Uses the service's stored previous spec |
| Database (Prisma) | `npx prisma migrate resolve --rolled-back <migration-name>` | Only safe if the migration is actually reversible |

## Secrets Management Options

| Approach | Good for | Watch out for |
|---|---|---|
| Platform env vars (Vercel/Railway/Heroku UI) | Small teams, few secrets | No audit trail, no rotation tooling |
| AWS Secrets Manager / Parameter Store | AWS-native infra | Cost per secret + API call; needs IAM wiring |
| HashiCorp Vault | Multi-cloud, dynamic secrets (DB creds) | Operational overhead of running Vault itself |
| Doppler / Infisical | Fast setup, good DX | Third-party has your secrets |
| SOPS + git | GitOps workflows, infra-as-code | Key management (age/PGP) is still on you |
| `.env` files | Local dev only | **Never** ship to production — not a secrets manager |

## Failure Modes & Edge Cases

- **Blue-green + non-reversible migration**: if the new schema drops a
  column the old (blue) version still reads, an instant rollback to blue
  will crash it. Migrations must be backward-compatible with the version
  being replaced, not just forward-compatible — this applies even though
  blue-green looks like an atomic cutover.
- **Canary + sticky sessions**: if the load balancer doesn't pin a user to
  one version for their whole session, a user can bounce between v1 and v2
  mid-session, corrupting client-side state that assumes one version's
  contract. Verify LB session affinity before running a canary on stateful
  UIs.
- **Rolling + shared cache with a changed serialization format**: old
  instances write cache entries the new format can't read (or vice versa)
  while both versions run simultaneously. Version cache keys when the
  payload shape changes, not just when the schema does.
- **Health check false positives during startup**: a `startupProbe` set
  too aggressively (short `failureThreshold`) kills slow-starting
  containers (JIT warmup, cold cache fill) before they're ready — this
  looks like "the deploy is failing" when it's actually "the probe is too
  impatient." Check the app's real cold-start time before tuning probes.
- **Health check that reports healthy while a dependency is down**: a
  `/health` that only checks `process.uptime()` will report 200 while the
  database is unreachable, so the LB keeps routing traffic to a broken
  instance. Prefer a readiness check that verifies real dependencies (see
  `/health/detailed` pattern in SKILL.md), and route LB decisions off
  readiness, not liveness.
- **Rollback tested only in staging, never under load**: a rollback path
  that works with zero traffic can still fail under production connection
  counts (connection pool exhaustion during the double-connect window).
  Where feasible, rehearse rollback against a staging environment with
  synthetic load, not just a cold deploy.
- **Secrets rotated mid-deploy**: rotating a secret (e.g. `JWT_SECRET`)
  during a rolling deploy invalidates sessions signed by instances still
  running the old value. Coordinate secret rotation with deploy completion,
  not deploy start.

## Kubernetes Probe Tuning Notes

- `startupProbe.failureThreshold * periodSeconds` = max allowed startup
  time. Set this above your worst-case cold start (include JIT warmup,
  connection pool fill, cache prime), not your typical case.
- `readinessProbe` failures should remove the pod from service *without*
  restarting it — a transient dependency blip shouldn't kill a healthy
  process. `livenessProbe` failures restart the pod — reserve this for
  "the process itself is stuck," not "a dependency is slow."
- If `livenessProbe` and `readinessProbe` hit the same endpoint with the
  same logic, a slow dependency can trigger unnecessary restarts (the
  liveness probe fails for the same reason the readiness probe correctly
  failed). Give them different endpoints/semantics when dependency checks
  are involved.
