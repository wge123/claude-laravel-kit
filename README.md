# Claude Code — Laravel Kit

A curated set of Claude Code skills, agents, workflows, and slash commands for a Laravel stack.

## Install

Copy the contents of each folder into your `~/.claude/` directory (create the subfolders if they don't exist):

```bash
cp -R skills/*    ~/.claude/skills/
cp -R agents/*    ~/.claude/agents/
cp -R workflows/* ~/.claude/workflows/
cp -R commands/*  ~/.claude/commands/
```

Restart Claude Code (or start a new session) and everything is picked up automatically. Skills trigger on their own when relevant, or invoke them explicitly with `/<skill-name>`. Agents are used via the Agent tool (Claude picks them, or ask for one by name). Commands are `/command-name`.

## Skills

### Laravel core
- **laravel-patterns** — architecture, routing/controllers, Eloquent, service layers, queues, events, caching, API resources
- **laravel-security** — authn/authz, validation, CSRF, mass assignment, file uploads, secrets, rate limiting
- **laravel-tdd** — PHPUnit/Pest TDD, factories, database testing, fakes
- **laravel-verification** — verification loop: env checks, linting, static analysis, tests, security scans

### Backend & data
- **api-design** — REST resource naming, status codes, pagination, versioning, rate limiting
- **backend-patterns** — server-side patterns (Node-flavored but the service/repository/N+1/caching ideas carry over)
- **database-migrations** — schema changes, backfills, rollbacks, zero-downtime deploys
- **postgres-patterns** — query optimization, schema design, indexing
- **docker-patterns** — Dockerfiles, compose, container debugging
- **deployment-patterns** — CI/CD, blue-green/canary, health checks, rollbacks
- **cloud-infrastructure-security** — cloud/IAM/CI-CD security checklist
- **security-review** — security checklist for auth, user input, secrets, endpoints, payments

### Testing & quality
- **tdd-workflow** — write-tests-first workflow
- **e2e-testing** — Playwright patterns, Page Object Model, flaky-test strategies
- **playwright-cli** — browser automation for testing, screenshots, form filling
- **diagnosing-bugs** — structured diagnosis loop for hard bugs and perf regressions
- **build-fix** — incremental build/type-error fixing with minimal diffs
- **coding-standards** — KISS/DRY/YAGNI, naming, error handling, code smells
- **audit-global / audit-implement / audit-review** — three-stage parallel codebase audit pipeline (pairs with the `/audit-pipeline` command)

### Planning & thinking
- **blueprint** — multi-session construction plans with self-contained step briefs
- **blueprint-review** — multi-expert adversarial review of a blueprint (detects Laravel/Livewire/Alpine and dispatches matching experts)
- **light-plan** — quick single-PR plan artifact
- **full-pipeline** — idea → blueprint → review → autopilot → verification in one invocation
- **post-flight** — post-implementation verification + manual test plan
- **walkthrough** — read a plan together until it's a deterministic runsheet
- **brainstorming / grilling / grill-with-docs** — thought partner, Socratic stress-testing, with-ADRs variant
- **weigh** — structured debate for decisions ("should I X or Y")
- **strategy-red-team** — attack a plan's load-bearing assumptions, ranked failure modes
- **prompt-builder / prompt-optimizer** — draft or improve prompts
- **ask-user-question** — structured requirements clarification
- **repo-study** — clone and deeply understand a GitHub repo via multi-agent fan-out

### Utilities
- **caveman** — ultra-terse output mode (~65% fewer tokens) for grind sessions
- **claude-api** — Anthropic API patterns if you build on the Claude API
- **workflow-creator / writing-great-skills** — author your own workflows and skills
- **deep-research / exa-search** — web research (require the firecrawl/exa MCP servers — skip if you don't have them)
- **excalidraw** — diagrams (requires the Excalidraw MCP server)

## Agents

Reviewers: **code-reviewer**, **security-reviewer**, **database-reviewer**, **typescript-reviewer**, **python-reviewer**
Builders: **autopilot** (autonomous plan-and-execute), **build-error-resolver**, **refactor-cleaner**, **performance-optimizer**, **tdd-guide**, **e2e-runner**
Planning/docs: **architect**, **planner**, **doc-updater**, **docs-lookup** (needs the context7 MCP), **loop-operator**

## Workflows

Multi-agent orchestration scripts (run via the Workflow tool, e.g. "run the bug-hunt workflow"):
- **bug-hunt** — parallel bug finders with adversarial verification
- **deep-review** — deep multi-dimension code review
- **design-judge** — panel-judged design comparison

## Commands

`/plan`, `/code-review`, `/codebase-review`, `/audit-pipeline`, `/smart-commit`, `/tdd`, `/deepthink`, `/docs` (needs context7 MCP), `/prompt-pipeline`, `/save-session`, `/resume-session`, `/python-review`

## Notes

- A few example files mention tools from the original author's personal setup (a "second-brain" note system). They're inert — Claude will ignore tools that aren't installed.
- Nothing here requires paid third-party services except the optional MCP-backed skills flagged above.
