# Using this kit with Bitbucket

Claude Code (and several tools in this kit — `/smart-commit`, `/code-review`,
the `commit-push-pr` flows) assume **GitHub** and reach for the `gh` CLI. On
Bitbucket `gh` doesn't work, so PR creation and review-fetching silently fail
until you tell Claude otherwise. This doc fixes that.

`git` itself is unaffected — clone/commit/push/pull work normally over HTTPS or
SSH. Only the **PR / API** layer needs adapting.

> **Which Bitbucket?** This covers **Bitbucket Cloud** (`bitbucket.org`) as the
> primary path, with a **Server / Data Center** (self-hosted) section at the end.
> They use different API versions and auth. If you don't know which you have:
> a `bitbucket.org/<workspace>/...` URL is Cloud; a company-hosted domain is
> Server/Data Center.

---

## Bitbucket Cloud

### 1. Auth (once)

Create an **API token** (Atlassian account → Security → API tokens) or a
**Repository/Workspace Access Token** (repo Settings → Access tokens) with
`Pull requests: write` and `Repositories: read` scopes. Store it so Claude can
use it without it ever landing in a command Claude sees:

```bash
# ~/.zshrc (or a private, gitignored env file you source)
export BITBUCKET_WORKSPACE="your-workspace"
export BITBUCKET_USER="you@example.com"     # Atlassian email (Cloud API tokens)
export BITBUCKET_TOKEN="…"                  # the API/access token
```

The kit's `block-secret-access` hook blocks `printenv` and `cat`-ing env files,
so these stay out of the transcript. Reference them via `$BITBUCKET_TOKEN` in
commands — never paste the literal token.

### 2. Create a PR from the CLI

```bash
# current branch -> main
curl -sX POST \
  -u "$BITBUCKET_USER:$BITBUCKET_TOKEN" \
  -H "Content-Type: application/json" \
  "https://api.bitbucket.org/2.0/repositories/$BITBUCKET_WORKSPACE/<repo-slug>/pullrequests" \
  -d '{
    "title": "Add crew budget summary",
    "source": { "branch": { "name": "'"$(git branch --show-current)"'" } },
    "destination": { "branch": { "name": "main" } },
    "description": "…",
    "close_source_branch": true
  }'
```

Other handy calls (same auth):

```bash
BASE="https://api.bitbucket.org/2.0/repositories/$BITBUCKET_WORKSPACE/<repo-slug>"
curl -s -u "$BITBUCKET_USER:$BITBUCKET_TOKEN" "$BASE/pullrequests?state=OPEN"           # list open PRs
curl -s -u "$BITBUCKET_USER:$BITBUCKET_TOKEN" "$BASE/pullrequests/<id>/diff"            # PR diff (for review)
curl -s -u "$BITBUCKET_USER:$BITBUCKET_TOKEN" "$BASE/commits/<sha>/statuses"            # pipeline status
```

### 3. Tell Claude to use Bitbucket, not `gh`

Paste this into the repo's `CLAUDE.md` (or your global one) so Claude never
reaches for `gh`:

```markdown
## Git host: Bitbucket Cloud
- This repo is on Bitbucket Cloud, NOT GitHub. Do NOT use the `gh` CLI — it will fail.
- Create/list/inspect PRs via the Bitbucket REST API v2 with curl and
  `-u "$BITBUCKET_USER:$BITBUCKET_TOKEN"` (see BITBUCKET.md). Never echo the token.
- Repo slug: <repo-slug>. Workspace: env $BITBUCKET_WORKSPACE. Default branch: main.
- `git` push/pull/commit work normally.
```

With that in `CLAUDE.md`, the kit's planning/review skills work as-is; only the
final "open a PR" step routes through curl instead of `gh`.

---

## Bitbucket Server / Data Center (self-hosted)

Different API (v1.0) and auth (HTTP access token as a Bearer, not Basic).

```bash
export BITBUCKET_HOST="https://bitbucket.yourco.com"
export BITBUCKET_PROJECT="ENG"            # project key
export BITBUCKET_TOKEN="…"                # HTTP access token, Repo: write
```

Create a PR:

```bash
curl -sX POST \
  -H "Authorization: Bearer $BITBUCKET_TOKEN" \
  -H "Content-Type: application/json" \
  "$BITBUCKET_HOST/rest/api/1.0/projects/$BITBUCKET_PROJECT/repos/<repo-slug>/pull-requests" \
  -d '{
    "title": "Add crew budget summary",
    "fromRef": { "id": "refs/heads/'"$(git branch --show-current)"'" },
    "toRef":   { "id": "refs/heads/main" }
  }'
```

CLAUDE.md snippet — same idea, note the Bearer auth and v1.0 base
(`$BITBUCKET_HOST/rest/api/1.0/projects/<KEY>/repos/<slug>/pull-requests`).

---

## Tools in the kit that assume `gh`

- `commands/smart-commit.md` — the commit logic is host-agnostic; only a "push &
  open PR" tail would use `gh`. Commit locally, then open the PR via curl above.
- `/code-review` — reviews local diffs fine; to review a *remote* PR, fetch the
  diff with the `pullrequests/<id>/diff` call and feed it in.
- Anything that says "gh pr create" — substitute the curl PR call.

If you'll do this a lot, wrap the PR-create curl in a shell function
(`bbpr() { … }`) in your `~/.zshrc` and reference `bbpr` in CLAUDE.md — then
Claude has a one-word, host-correct command to call.
