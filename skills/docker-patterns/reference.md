# Docker Patterns -- Reference

Deeper material that doesn't need to be in SKILL.md's critical path. Read this
when the base patterns aren't enough: you're debugging a failure mode, working
in a language SKILL.md doesn't show, or need the full flag/decision detail.

## Failure Mode Decision Table

| Symptom | Likely cause | Check | Fix |
|---|---|---|---|
| Container exits immediately after `up` | Foreground process not PID 1, or CMD errors on boot | `docker compose logs <service>` | Fix the startup error; ensure CMD runs the long-lived process, not a wrapper that exits |
| `port is already allocated` | Another container or host process holds the port | `lsof -i :<port>` / `docker ps` | Stop the conflicting process, or remap the host port |
| Bind mount shows empty/host-owned files, permission denied inside container | UID/GID mismatch between host and container user | `docker compose exec app id` vs host `id` | Match `USER` UID to host UID in dev, or `chown` in an entrypoint |
| `depends_on` service marked healthy but app still can't connect | Healthcheck passes before the service is actually ready to accept the app's specific connection type | Test the exact connection the app makes, not just the healthcheck probe | Tighten the healthcheck test, or add app-side retry/backoff on connect |
| DNS resolution fails between services (`getaddrinfo ENOTFOUND db`) | Services on different Compose networks, or service not yet started | `docker compose exec app nslookup db`, `docker network inspect <project>_default` | Put both services on the same network; confirm service name (not container name) is used |
| Container OOMKilled | `mem_limit`/`deploy.resources.limits.memory` too low for actual usage | `docker stats`, `docker inspect <container>` -> `OOMKilled: true` | Raise the limit or fix a memory leak; don't just remove the limit |
| Build works locally, fails in CI | Layer cache differences, or `.dockerignore` excluding something CI needs | Build with `--no-cache` locally to reproduce | Make the Dockerfile cache-agnostic; fix `.dockerignore` |
| Hot reload not picking up changes | Bind mount misconfigured, or file watcher hitting inotify limits (Linux) | `docker compose exec app ls -la /app/<file>` matches host edit | Fix the mount path; raise `fs.inotify.max_user_watches` on the host |
| `docker compose down -v` deleted data unexpectedly | `-v` also removes named volumes | -- | Never reach for `-v` out of habit; it's destructive by design |

## Debugging Commands (full set)

```bash
# View logs
docker compose logs -f app           # Follow app logs
docker compose logs --tail=50 db     # Last 50 lines from db

# Execute commands in running container
docker compose exec app sh           # Shell into app
docker compose exec db psql -U postgres  # Connect to postgres

# Inspect
docker compose ps                     # Running services
docker compose top                    # Processes in each container
docker stats                          # Resource usage
docker inspect <container>            # Full container metadata (mounts, env, healthcheck state)

# Rebuild
docker compose up --build             # Rebuild images
docker compose build --no-cache app   # Force full rebuild

# Clean up
docker compose down                   # Stop and remove containers
docker compose down -v                # Also remove volumes (DESTRUCTIVE)
docker system prune                   # Remove unused images/containers
docker system prune -a --volumes      # Aggressive: also unused images + volumes (DESTRUCTIVE)
```

### Debugging Network Issues

```bash
# Check DNS resolution inside container
docker compose exec app nslookup db

# Check connectivity
docker compose exec app wget -qO- http://api:3000/health

# Inspect network
docker network ls
docker network inspect <project>_default
```

## Volume Strategy Decision Table

| Need | Use | Why |
|---|---|---|
| Data must survive `down`/recreate (databases, queues) | Named volume | Docker-managed, portable across container recreation |
| Live-edit source with hot reload | Bind mount | Host changes reflect instantly in the container |
| Protect a container-generated dir from being shadowed by a bind mount (`node_modules`, `.next`, `vendor`) | Anonymous volume layered after the bind mount | Compose applies mounts in order; the anonymous volume "wins" for that subpath |
| One-time seed/init file (SQL script, config) | Bind mount, read-only if possible | No need for Docker-managed lifecycle; `:ro` prevents the container from mutating your source file |
| Scratch space that shouldn't persist or touch disk | `tmpfs` | Fastest, and guarantees cleanup + no leftover secrets on disk |

## Healthcheck Patterns by Service

```yaml
# Postgres
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U postgres"]
  interval: 5s
  timeout: 3s
  retries: 5

# MySQL / MariaDB
healthcheck:
  test: ["CMD", "mysqladmin", "ping", "-h", "localhost"]
  interval: 5s
  timeout: 3s
  retries: 5

# MongoDB
healthcheck:
  test: ["CMD", "mongosh", "--eval", "db.adminCommand('ping')"]
  interval: 5s
  timeout: 3s
  retries: 5

# Redis
healthcheck:
  test: ["CMD", "redis-cli", "ping"]
  interval: 5s
  timeout: 3s
  retries: 5

# RabbitMQ
healthcheck:
  test: ["CMD", "rabbitmq-diagnostics", "-q", "ping"]
  interval: 10s
  timeout: 5s
  retries: 5

# Elasticsearch / OpenSearch
healthcheck:
  test: ["CMD-SHELL", "curl -sf http://localhost:9200/_cluster/health || exit 1"]
  interval: 10s
  timeout: 5s
  retries: 10

# Generic HTTP app
healthcheck:
  test: ["CMD", "wget", "-qO-", "http://localhost:3000/health"]
  interval: 30s
  timeout: 3s
  retries: 3
```

## Multi-Stage Dockerfile Patterns by Language

SKILL.md's dev/build/production example is Node-shaped. Same shape, other runtimes:

```dockerfile
# Python (pip + venv, keeps the venv out of the final layer's build tools)
FROM python:3.12-slim AS deps
WORKDIR /app
COPY requirements.txt .
RUN python -m venv /venv && /venv/bin/pip install --no-cache-dir -r requirements.txt

FROM python:3.12-slim AS production
WORKDIR /app
RUN addgroup --system app && adduser --system --ingroup app app
COPY --from=deps /venv /venv
COPY --chown=app:app . .
USER app
ENV PATH="/venv/bin:$PATH"
HEALTHCHECK --interval=30s --timeout=3s CMD curl -sf http://localhost:8000/health || exit 1
CMD ["gunicorn", "app:app", "--bind", "0.0.0.0:8000"]
```

```dockerfile
# Go (static binary, distroless final stage -- no shell, minimal attack surface)
FROM golang:1.23-alpine AS build
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o /server ./cmd/server

FROM gcr.io/distroless/static-debian12 AS production
COPY --from=build /server /server
USER nonroot:nonroot
EXPOSE 8080
ENTRYPOINT ["/server"]
```

```dockerfile
# Ruby (bundler with deployment mode, non-root)
FROM ruby:3.3-slim AS deps
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle config set deployment 'true' && bundle install

FROM ruby:3.3-slim AS production
WORKDIR /app
RUN groupadd -r app && useradd -r -g app app
COPY --from=deps /app/vendor/bundle /app/vendor/bundle
COPY --chown=app:app . .
USER app
RUN bundle config set deployment 'true'
HEALTHCHECK --interval=30s --timeout=3s CMD curl -sf http://localhost:3000/health || exit 1
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
```

## BuildKit Cache Mounts

Speeds up repeat builds without baking package-manager caches into image layers
(requires `DOCKER_BUILDKIT=1`, on by default in recent Docker):

```dockerfile
# npm
RUN --mount=type=cache,target=/root/.npm npm ci

# pip
RUN --mount=type=cache,target=/root/.cache/pip pip install -r requirements.txt

# go
RUN --mount=type=cache,target=/root/.cache/go-build go build ./...
```

## Compose Profiles and Watch Mode

```yaml
# Profiles: opt-in services (e.g. debugging tools, seldom-used workers)
services:
  app:
    # always runs
  pgadmin:
    profiles: ["tools"]     # only starts with: docker compose --profile tools up
```

```yaml
# `docker compose watch` (Compose v2.22+): sync/rebuild without a bind mount + nodemon combo
services:
  app:
    develop:
      watch:
        - action: sync
          path: ./src
          target: /app/src
        - action: rebuild
          path: package.json
```

## Resource Limits and Restart Policies

| Setting | Where | Use for |
|---|---|---|
| `deploy.resources.limits.cpus` / `.memory` | prod overlay | Prevent one runaway service from starving the host |
| `restart: always` | prod overlay | Long-running services that should survive host reboot / crash |
| `restart: on-failure:5` | dev or prod | One-off/worker containers that should retry a bounded number of times, not loop forever on a real bug |
| `restart: "no"` (default) | dev | One-shot tasks (migrations, seed scripts) -- a restart loop on a failed migration hides the error |

## `docker compose vs.` Orchestration

Compose is for local development and single-host workloads. Reach for
Kubernetes, ECS, or Swarm once you need any of: multi-host scheduling,
rolling deploys with health-gated rollout, autoscaling, or service mesh /
advanced traffic policies. Running `docker compose up -d` directly on a
production box is fine for a single small VM with low blast-radius tolerance
and nothing else -- don't reach for an orchestrator you don't need yet, but
don't keep outgrowing Compose in place either.

## Anti-Patterns

```
# BAD: Using docker compose in production without orchestration
# Use Kubernetes, ECS, or Docker Swarm for production multi-container workloads
# past single-host scale (see decision note above)

# BAD: Storing data in containers without volumes
# Containers are ephemeral -- all data lost on restart without volumes

# BAD: Running as root
# Always create and use a non-root user

# BAD: Using :latest tag
# Pin to specific versions for reproducible builds

# BAD: One giant container with all services
# Separate concerns: one process per container

# BAD: Putting secrets in docker-compose.yml
# Use .env files (gitignored) or Docker secrets

# BAD: docker compose down -v out of habit
# -v deletes named volumes -- only use it when you actually mean to destroy data

# BAD: Healthcheck that only checks "process is running"
# Check the thing dependents actually need (DB accepts connections, HTTP 200 on /health)
```
