# Light Plan — Reference

Deeper material that doesn't need to be in SKILL.md on every run. Read this
when you're deciding whether light-plan is even the right tool, when an
acceptance criterion or manual test hint isn't coming out testable, or when
the plan file isn't being picked up by post-flight.

## light-plan vs blueprint — decision table

| Signal | light-plan | blueprint |
|---|---|---|
| Fits in one PR / one sitting | Yes | — |
| Spans multiple sessions or multiple PRs | — | Yes |
| Needs a dependency graph / parallel step execution | — | Yes |
| Needs adversarial review before execution | — | Yes |
| You mainly want a post-flight-readable artifact | Yes | Yes (also works) |
| Task is small enough you're tempted to skip planning entirely | Yes (still write the file) | — |
| Multiple agents will work on different steps concurrently | — | Yes |

If you're unsure mid-write — e.g. the "Scope" section is growing past a
handful of files, or "Out of scope" is doing more work than "Scope" — that's
usually the signal to stop and switch to blueprint instead of forcing it
into one light plan.

## Writing testable acceptance criteria

The single most common failure mode in light plans is acceptance criteria
that read like status updates instead of tests.

| Bad (not testable) | Good (testable) |
|---|---|
| "The page works" | "Navigating to /crews/assign renders a list of unassigned crews" |
| "Filters are implemented" | "Selecting a status in the filter dropdown re-renders the table with only matching rows" |
| "Handles errors" | "Submitting the form with an empty crew field shows a validation message and does not persist" |
| "Export works correctly" | "Running `brain export --since 2026-01-01` writes one .md file per matching entry to ./out/" |
| "Webhook is secure" | "POST to /webhooks/payment with an invalid signature returns 400 and does not process the event" |

Rule of thumb: if you can't picture the exact click/command and the exact
observable result, rewrite it until you can.

## Manual Test Hints — why this section exists

`post-flight` (Phase 0) reads the plan file's acceptance criteria and Manual
Test Hints directly to generate its test plan — see
`~/.claude/skills/post-flight/SKILL.md`. If this section is thin or absent,
post-flight has nothing project-specific to work from and falls back to
generic smoke checks. Write hints as if handing the plan to a QA person who
has never seen the feature:

- Name the exact action (click, command, request) — not "test the feature."
- Include at least one edge case or failure path, not just the happy path.
- If the change touches an integration (external API, another service,
  cross-database join), give it its own hint — those are exactly what
  automated tests in the same session are least likely to cover.

## File discovery — how post-flight finds this plan

Post-flight scans `.plans/`, then `plans/`, then `.autopilot/`, for the most
recent `.md` file matching the current branch name or containing relevant
objectives. Two implications:

- **Always use the `.plans/light-plan-<slug>.md` naming convention.** A plan
  saved elsewhere, or with a name that shares nothing with the branch or
  objective wording, may not be found.
- **One light plan per unit of work.** If you re-run light-plan for a
  materially different objective on the same branch, use a new slug rather
  than overwriting — post-flight (and future sessions) should be able to
  tell which plan covers which change.

## Edge cases

| Situation | What to do |
|---|---|
| No git repo / no branch | Write `**Branch:** none (no git repo)` — don't fabricate a branch name |
| `.plans/` doesn't exist yet | Create it — this is expected on a repo's first light-plan run |
| Objective is vague ("clean up the auth code") | Ask a clarifying question before writing the file rather than guessing scope; a plan built on a guessed objective produces acceptance criteria nobody asked for |
| Task turns out bigger once you start scoping it | Stop, tell the user this looks like blueprint-sized work, and let them decide before you keep writing |
| Re-planning after scope changed mid-session | Overwrite the same file (light plans aren't version-tracked like blueprint's Change Log) — but call out in the objective what changed |
| No routes/endpoints and nothing to create (pure refactor) | Omit those Scope subsections entirely rather than leaving them empty — see template.md comments |

## Testing validate.sh against the bundled example

`examples/sample.md` lives at that path on purpose — it's documentation, not
a plan output, so it's exempt from the naming/location convention the
script enforces. Running `scripts/validate.sh examples/sample.md` directly
is expected to FAIL with two errors (bad filename, not under `.plans/`) —
that's the script correctly enforcing the convention against a file that
was never meant to satisfy it, not a bug in either file.

To actually dry-run the checks the example's *content* would pass, copy it
into place first:

```
mkdir -p .plans
cp examples/sample.md .plans/light-plan-crew-assignment.md
scripts/validate.sh .plans/light-plan-crew-assignment.md   # → OK
rm .plans/light-plan-crew-assignment.md   # clean up, it's a fixture copy
```

## Why light-plan has no Change Log / dependency graph

Those exist in blueprint because multi-step, multi-agent execution needs an
audit trail of mutations and a computed execution order. A light plan is a
single unit of work executed in one sitting by one session — if it starts
needing either of those, that's the signal it should have been a blueprint
(see decision table above), not a reason to add the machinery here.
