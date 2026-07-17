# Worked Example

Small, representative worked example: input plan → red-team output. Read
this to calibrate tone, specificity, and length — not as a template to
copy structurally (use `template.md` for that).

## Input (what the user pointed the skill at)

`.plans/realtime-agency-triage.md`:

> **Plan: real-time agency triage**
> Right now `agency-triage` runs nightly at 03:52 via launchd — Sonnet
> classifies new tasks, Opus verifies the ambiguous/not-agentic ones. That
> means a task added at 9am doesn't get an agency tag until the next
> morning, so same-day autopilot runs skip it.
>
> Proposal: move classification into `todo_add` itself — call the Sonnet
> classifier synchronously on every task creation, before the Notion
> write returns. Drop the nightly batch job entirely once this ships.
> Users get an agency tag instantly, autopilot can drain the agentic
> queue same-day, and we delete a moving part (the launchd job).
> Target: ship this week, since the batch job is simple to remove.

## Output

## Red-Team: Move agency classification from nightly batch into synchronous `todo_add`

### Top Kill-Assumptions (ranked, 3–5 max)

- **Claim:** Calling the classifier synchronously inside `todo_add` is fast enough that users won't notice or be blocked by it.
- **Fails if:** the Sonnet classification call adds noticeable latency (say, >1–2s) to every single task creation, including the fast ad-hoc "quick add a todo" path that currently returns near-instantly.
- **Evidence to get this week:** time ten real `todo_add` calls today against the current nightly-batch classifier code path (even if not wired synchronously yet) and record p50/p95 latency.
- **Kill criterion:** if p95 added latency exceeds ~1.5s, synchronous-in-the-critical-path is the wrong shape — needs to be async/fire-and-forget instead.
- **Cheapest test:** a 20-line script that calls the existing classifier function directly with 10 sample task titles and prints wall-clock time — no integration work needed to get this number.

- **Claim:** Dropping the nightly batch job is safe, because its only job was to classify tasks that existed but weren't yet classified — if every task gets classified at creation, there's nothing left for a batch job to do.
- **Fails if:** any task ever gets created through a path that bypasses `todo_add` (direct Notion edits, imports, the `todo_mirror` no-nid promotion path mentioned in the second-brain rules, or a future integration) — those tasks will sit permanently untriaged with the batch job gone, since nothing else re-scans for NULL agency.
- **Evidence to get this week:** grep the todos store/CLI for every code path that inserts a task row without going through `todo_add`'s classification hook — `todo_mirror`'s no-nid promotion is the one already documented as a separate write path.
- **Kill criterion:** if even one non-`todo_add` write path exists and isn't also patched, the batch job (or a weekly sweep) needs to stay as a safety net rather than being deleted outright.
- **Cheapest test:** don't delete the launchd job this week — demote it from nightly to weekly as a backstop, and only remove it entirely once every write path is confirmed to classify synchronously.

- **Claim:** Opus verification of ambiguous/not-agentic tasks can also move into the synchronous path without changing cost or user experience.
- **Fails if:** the plan silently keeps the Sonnet step synchronous but leaves Opus verification on its old nightly cadence — then "real-time agency triage" is only half-real-time (agentic tasks show up instantly, but ambiguous ones still wait until 03:52 the next day), which contradicts the plan's own stated goal of same-day autopilot draining.
- **Evidence to get this week:** re-read the plan against the actual two-stage classifier (Sonnet classify → Opus verify ambiguous/not-agentic) — the brief above only mentions "the Sonnet classifier," which may be an intentional simplification or an oversight.
- **Kill criterion:** if Opus verification can't also run synchronously (cost or latency reasons), the plan needs to state explicitly that "real-time" means Sonnet's first pass only, with Opus verification staying batched — otherwise this ships as a partial fix people believe is a full one.
- **Cheapest test:** a 10-minute conversation (or a line in the plan doc) confirming whether Opus verification is in scope for this change or explicitly deferred.

### What's Well-Reasoned

Deleting the launchd job *if* every write path is covered is a legitimate
simplification rather than change for its own sake — one fewer moving part,
one fewer thing that can silently stop running (launchd jobs failing
silently is a known failure mode in this environment). The core insight —
that same-day autopilot needs same-day classification — is correctly
identified as the actual problem, and synchronous classification is a
reasonable mechanism for it, contingent on the latency claim above
holding up.

### What I Couldn't Assess

Actual token/dollar cost of calling Sonnet on every `todo_add` instead of
batching once nightly — the plan doesn't state current task-creation
volume, so I can't tell whether per-call cost is negligible or adds up.
That's a number the user has and I don't; worth pulling from whatever
tracks API spend before shipping.

---

**Next action:** run the 20-line latency script (Kill-Assumption #1) —
it's the cheapest test and gates whether synchronous-in-path is even the
right shape before touching the launchd job or the write-path audit.

Capture this red-team to the vault? (y/n)
Create one task per this-week test? (y/n)
