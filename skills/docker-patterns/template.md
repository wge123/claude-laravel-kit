# Template: Dockerfile + docker-compose.yml

Fill-in skeleton for the artifact this skill produces: a multi-stage `Dockerfile`
and a matching `docker-compose.yml` (+ override/prod split) for one service stack.
Copy the blocks you need into the target repo, then work through every `<!-- FILL:
-->` comment before deleting it. Comments are instructions, not documentation --
none should survive into the committed file.

## Dockerfile

```dockerfile
# <!-- FILL: base image + exact version tag. Never :latest -- pin so builds are
#      reproducible (node:22.12-alpine3.20, python:3.12-slim, golang:1.23-alpine). -->
FROM <language>:<exact-version>-<variant> AS deps
WORKDIR /app
# <!-- FILL: copy only the dependency manifest(s) first so this layer caches
#      independently of source changes (package.json+lock, requirements.txt,
#      go.mod+sum, Gemfile+lock). -->
COPY <manifest-files> ./
RUN <install-deps-command>            # <!-- FILL: npm ci / pip install -r / go mod download / bundle install -->

# --- dev stage: hot reload, debug tooling, source bind-mounted at runtime ---
FROM <language>:<exact-version>-<variant> AS dev
WORKDIR /app
COPY --from=deps <deps-dir> <deps-dir>
COPY . .
EXPOSE <port>                          # <!-- FILL: port the dev server listens on -->
CMD ["<dev-command>"]                  # <!-- FILL: npm run dev / uvicorn --reload / air, etc. -->

# --- build stage: compiles/bundles, prunes dev-only deps ---
FROM <language>:<exact-version>-<variant> AS build
WORKDIR /app
COPY --from=deps <deps-dir> <deps-dir>
COPY . .
RUN <build-command>                    # <!-- FILL: npm run build / go build / omit for interpreted langs -->
RUN <prune-dev-deps-command>           # <!-- FILL: npm prune --production, or skip if not applicable -->

# --- production stage: minimal image, non-root, healthcheck ---
FROM <language>:<exact-version>-<variant> AS production
WORKDIR /app
# <!-- FILL: create + switch to a non-root user. Never run production as root. -->
RUN addgroup -g 1001 -S appgroup && adduser -S appuser -u 1001
USER appuser
COPY --from=build --chown=appuser:appgroup <build-output-dir> <build-output-dir>
COPY --from=build --chown=appuser:appgroup <runtime-deps-dir> <runtime-deps-dir>
ENV <RUNTIME_ENV_VAR>=production       # <!-- FILL: e.g. NODE_ENV=production -->
EXPOSE <port>
# <!-- FILL: a real endpoint that reflects app health, not just "process alive". -->
HEALTHCHECK --interval=30s --timeout=3s CMD <healthcheck-command> || exit 1
CMD ["<production-entrypoint>"]        # <!-- FILL: node dist/server.js / gunicorn app:app / ./bin/server -->
```

## docker-compose.yml (base, dev-oriented)

```yaml
services:
  app:
    build:
      context: .
      target: dev                      # <!-- FILL: matches the dev stage above -->
    ports:
      - "<host-port>:<container-port>"
    volumes:
      - .:/app                         # bind mount for hot reload
      - /app/<deps-dir>                # <!-- FILL: anonymous volume protecting container-installed deps
      #                                     from being shadowed by the bind mount above -->
    environment:
      - DATABASE_URL=<scheme>://<user>:<pass>@db:<port>/<db-name>  # <!-- FILL -->
      - <OTHER_ENV_VARS>                # <!-- FILL: whatever the app reads at boot -->
    depends_on:
      db:
        condition: service_healthy     # <!-- FILL: service_started if the dependency has no healthcheck -->
    command: <dev-command>              # <!-- FILL: only if it differs from the image CMD -->

  db:
    image: <db-image>:<exact-version>   # <!-- FILL: postgres:16-alpine, mysql:8.4, mongo:7, etc. -->
    ports:
      - "127.0.0.1:<port>:<port>"       # bind to localhost only -- never 0.0.0.0 in shared/prod envs
    environment:
      <DB_USER_VAR>: <value>            # <!-- FILL -->
      <DB_PASSWORD_VAR>: <value>        # <!-- FILL: local dev only; prod uses secrets, see reference.md -->
      <DB_NAME_VAR>: <value>
    volumes:
      - <service>data:/<data-dir>       # <!-- FILL: named volume so data survives container recreation -->
    healthcheck:
      test: ["CMD-SHELL", "<healthcheck-probe>"]  # <!-- FILL: pg_isready -U ..., mysqladmin ping, redis-cli ping -->
      interval: 5s
      timeout: 3s
      retries: 5

  # <!-- FILL: repeat a service block per dependency (cache, queue, mail catcher, etc).
  #      Only include services this project actually needs -- don't pad the stack. -->

volumes:
  <service>data:                        # <!-- FILL: one named volume per stateful service -->
```

## docker-compose.prod.yml (overlay, explicit `-f` only)

```yaml
services:
  app:
    build:
      target: production                # <!-- FILL: matches the production stage above -->
    restart: always
    security_opt:
      - no-new-privileges:true
    read_only: true
    tmpfs:
      - /tmp
    cap_drop:
      - ALL
    deploy:
      resources:
        limits:
          cpus: "<n>"                    # <!-- FILL: based on observed load, not a guess -->
          memory: <n>M
    # ports intentionally omitted here if a reverse proxy/orchestrator fronts the service
```

## .dockerignore

```
<!-- FILL: start from SKILL.md's baseline list and add anything project-specific
     (build caches, local secrets, IDE dirs). Never ship .git or .env. -->
```

## Sanity pass before handing back the artifact

- [ ] Every `<!-- FILL -->` comment removed or resolved.
- [ ] Base images pinned to exact versions, not `:latest`.
- [ ] Production stage runs as a non-root `USER`.
- [ ] Production stage has a real `HEALTHCHECK`.
- [ ] No secret values hardcoded in `ENV`/`environment:` -- only var names or `.env` refs.
- [ ] Stateful services use named volumes, not anonymous ones.
- [ ] `.dockerignore` present and excludes `.git`, `.env`, `node_modules`/equivalent.
- [ ] Run `scripts/validate.sh <Dockerfile> <compose-file>` from this skill and confirm it passes.
