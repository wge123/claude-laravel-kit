# Worked Example: FastAPI + Celery Worker + Postgres + Redis

A complete, realistic fill of `template.md` for a Python API with a background
worker. Concrete stand-in for "here's what the finished artifact looks like."

## Dockerfile

```dockerfile
FROM python:3.12-slim AS deps
WORKDIR /app
COPY requirements.txt ./
RUN python -m venv /venv && /venv/bin/pip install --no-cache-dir -r requirements.txt

FROM python:3.12-slim AS dev
WORKDIR /app
COPY --from=deps /venv /venv
COPY . .
ENV PATH="/venv/bin:$PATH"
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--reload"]

FROM python:3.12-slim AS production
WORKDIR /app
RUN addgroup --system app && adduser --system --ingroup app app
COPY --from=deps /venv /venv
COPY --chown=app:app . .
USER app
ENV PATH="/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=3s CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health')" || exit 1
CMD ["gunicorn", "app.main:app", "-k", "uvicorn.workers.UvicornWorker", "--bind", "0.0.0.0:8000"]
```

## docker-compose.yml

```yaml
services:
  api:
    build:
      context: .
      target: dev
    ports:
      - "8000:8000"
    volumes:
      - .:/app
    environment:
      - DATABASE_URL=postgresql://postgres:postgres@db:5432/app_dev
      - REDIS_URL=redis://redis:6379/0
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_started

  worker:
    build:
      context: .
      target: dev
    volumes:
      - .:/app
    environment:
      - DATABASE_URL=postgresql://postgres:postgres@db:5432/app_dev
      - REDIS_URL=redis://redis:6379/0
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_started
    command: celery -A app.worker worker --loglevel=info

  db:
    image: postgres:16-alpine
    ports:
      - "127.0.0.1:5432:5432"
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres
      POSTGRES_DB: app_dev
    volumes:
      - pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 5s
      timeout: 3s
      retries: 5

  redis:
    image: redis:7-alpine
    ports:
      - "127.0.0.1:6379:6379"
    volumes:
      - redisdata:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      timeout: 3s
      retries: 5

volumes:
  pgdata:
  redisdata:
```

## docker-compose.prod.yml

```yaml
services:
  api:
    build:
      target: production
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
          cpus: "1.0"
          memory: 512M

  worker:
    build:
      target: production
    command: celery -A app.worker worker --loglevel=info
    restart: on-failure:5
    cap_drop:
      - ALL
    deploy:
      resources:
        limits:
          cpus: "1.0"
          memory: 512M
```

## .dockerignore

```
.git
.env
.env.*
__pycache__
*.pyc
.pytest_cache
.venv
venv
docker-compose*.yml
Dockerfile*
README.md
tests/
```

## Why these choices

- `api` and `worker` share one image (`target: dev` / `target: production`) built
  from the same `Dockerfile` -- one build, two commands, no duplicated image logic.
- `db` and `redis` bind to `127.0.0.1` only, even in dev, so nothing on the LAN
  can reach them by accident.
- `worker` gets `restart: on-failure:5` in prod, not `always` -- a Celery worker
  that's crash-looping on a bad task shouldn't retry forever and mask the bug.
- Healthchecks probe the actual protocol (`pg_isready`, `redis-cli ping`), not
  just "is the process alive."
