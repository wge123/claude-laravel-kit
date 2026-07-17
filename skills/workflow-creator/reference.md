# Workflow authoring reference

Deeper reference for the workflow-creator skill. Read when writing a non-trivial script,
choosing between orchestration primitives, or debugging a run.

## Contents
1. When a workflow (vs subagents / skills / agent teams)
2. Script API
3. Runtime constraints
4. Pipeline vs barrier — the decision rule
5. Quality patterns catalog
6. Launching, monitoring, resuming
7. Saving and reuse
8. Cost controls
9. Gotchas (field-tested)

## 1. When a workflow

The difference is **who holds the plan**: subagents/skills/agent-teams keep Claude as the
turn-by-turn orchestrator and every result lands in a context window; a workflow moves the loop,
branching, and intermediate results into a script, so the conversation holds only the final answer.

Reach for a workflow when: more agents than one conversation can coordinate (dozens–hundreds),
the same step runs across many items, the orchestration should be codified/rerunnable, or a
repeatable quality pattern (adversarial verify, judge panel) matters more than speed.
Don't when: a few delegated tasks per turn suffice (use Agent tool), mid-run user input is needed
(split into one workflow per stage), or the task is conversational/trivial.

Workflows are explicit opt-in: the user asked for one, ultracode is on, or a skill instructs it.

## 2. Script API

Script = `export const meta = {...}` (PURE literal: name, description required; whenToUse,
phases optional; phase titles matched exactly to `phase()`/`opts.phase`) + plain-JS body with
top-level `await`. No TypeScript syntax — annotations fail to parse.

- `agent(prompt, opts?) → Promise<any>` — spawn one subagent. Without `schema`, returns final
  text; with `schema` (JSON Schema) returns the validated object (model retries on mismatch).
  Returns `null` if skipped by the user or dead after retries. Opts:
  - `label` — display name in /workflows (`work:${item}` style aids filtering)
  - `phase` — progress-group assignment; use inside pipeline stages (global `phase()` races)
  - `model` — omit to inherit the session model (almost always right); set only when confident
    a tier fits (`'sonnet'` for mechanical stages, stronger for judge/verify)
  - `effort` — `'low'` for cheap mechanical stages; higher only for hardest verify/judge
  - `isolation: 'worktree'` — ONLY when agents mutate files in parallel and would conflict
    (~200–500ms + disk each; auto-removed if unchanged)
  - `agentType` — custom subagent type from the registry (composes with schema)
- `pipeline(items, stage1, stage2, ...)` — each item flows through all stages independently,
  NO barrier. Stage callbacks receive `(prevResult, originalItem, index)`. A throwing stage
  drops that item to `null`. Max 4096 items per call.
- `parallel(thunks)` — concurrent with a BARRIER; a throwing thunk resolves to `null` (the call
  never rejects) — `.filter(Boolean)` before use.
- `phase(title)` / `log(msg)` — progress grouping and narrator lines.
- `args` — the Workflow call's `args` value, verbatim. See gotcha #1.
- `budget` — `{total, spent(), remaining()}` for "+500k"-style token targets. Hard ceiling:
  agent() throws past it. Guard loops with `budget.total &&` (else remaining() is Infinity).
- `workflow(nameOrRef, args?)` — run a saved workflow (or `{scriptPath}`) as a child sharing
  the run's caps/budget. One nesting level only.

Banned in scripts (throw at runtime, would break resume): `Date.now()`, `Math.random()`,
argless `new Date()`. No filesystem or shell from the script itself — agents do all I/O;
the script only coordinates.

## 3. Runtime constraints

| Constraint | Value |
|---|---|
| Concurrent agents | min(16, cores − 2); excess queue |
| Total agents per run | 1,000 (runaway backstop) |
| Items per pipeline/parallel call | 4,096 |
| Mid-run user input | none — only permission prompts pause; stage-gates = separate workflows |
| Subagent permission mode | always acceptEdits + session tool allowlist (edits auto-approved; unlisted shell/MCP can still prompt mid-run — allowlist beforehand for long runs) |

## 4. Pipeline vs barrier

DEFAULT TO `pipeline()`. A barrier is correct ONLY when stage N needs cross-item context from
ALL of stage N−1: dedup/merge across the full set, early-exit on zero total, or prompts that
reference "the other findings". NOT justified by "I need to flatten first" (do it inside a
stage), "conceptually separate stages", or "cleaner code". Smell test: `parallel → transform →
parallel` where the transform has no cross-item dependency = rewrite as pipeline. Barrier
latency is real: with 5 finders where the slowest takes 3× the fastest, a barrier wastes 2/3
of the fast finders' wall-clock.

## 5. Quality patterns catalog

- **Fill → adversarial verify → retry-with-feedback** (see template.md, Pattern A): executor +
  independent verifier per item; failures re-run with the verifier's concrete issue list;
  bounded rounds; report `unresolved`. Field-proven 2026-07-14: 66 items, 52/14/3 per round,
  0 unresolved.
- **Adversarial verify (N refuters)**: spawn 3 skeptics prompted to REFUTE; kill on majority
  refute. Prevents plausible-but-wrong findings.
- **Perspective-diverse verify**: distinct lenses (correctness/security/perf/repro) instead of
  identical refuters when a finding can fail in more than one way.
- **Judge panel**: N independent attempts from different angles, parallel judges score,
  synthesize from the winner grafting runners-up. For wide solution spaces.
- **Loop-until-dry**: keep spawning finders until K consecutive rounds add nothing new. Dedup
  vs ALL seen (not vs confirmed) or judge-rejected findings reappear forever.
- **Multi-modal sweep**: parallel agents each searching a different way (by-container,
  by-content, by-entity, by-time).
- **Completeness critic**: final agent asks "what's missing?" — its findings seed the next round.
- **No silent caps**: any bound on coverage (top-N, sampling) must be `log()`ed.

Scale to the ask: "find bugs" → few finders, single-vote verify; "thorough audit" → larger
pool, 3–5-vote adversarial pass, synthesis stage.

## 6. Launching, monitoring, resuming

- Launch: Workflow tool with inline `script`, or `{scriptPath}` after editing the persisted
  file (every run writes its script under the session dir and returns the path).
- Runs execute in the background; a task-notification arrives on completion. Schedule a long
  fallback wakeup (1200s+) rather than polling.
- `/workflows` (user-facing): ↑/↓ select, Enter drill in, `f` filter by status, `p`
  pause/resume, `x` stop agent/run, `r` restart agent, `s` save as command.
- Resume: `Workflow({scriptPath, resumeFromRunId})` — the longest unchanged prefix of agent()
  calls returns cached results; edited/new calls run live. Same session only; exiting Claude
  Code starts fresh. Stop the prior run first. Many small agents preserve more progress than
  one long agent.
- Debugging: before diagnosing an empty/odd result, Read `<transcriptDir>/journal.jsonl` —
  one result line per completed agent with its actual return value.

## 7. Saving and reuse

- `/workflows` → select run → `s`. Locations: `.claude/workflows/` (project, shared; closest
  existing dir between cwd and repo root wins; project beats personal on name clash) or
  `~/.claude/workflows/` (personal, everywhere).
- A saved workflow runs as `/<name>` and via `Workflow({name})` or `workflow('<name>')`.
- Parameterize with `args` (script global) — but see gotcha #1: always keep a hardcoded default.

## 8. Cost controls

- Trial-slice first: one directory / narrow question before the full sweep.
- `Large workflow` warning at >25 agents or >1.5M projected tokens (advisory; suppressed under
  ultracode; the size-guideline setting replaces the 25 threshold).
- Size guideline (`/config` → Dynamic workflow size): small <5, medium <15, large <50 agents —
  advice to the author, prompts still override.
- Model: every agent inherits the session model unless the script routes a stage
  (`CLAUDE_CODE_SUBAGENT_MODEL` overrides both). Route mechanical stages to a smaller
  model/effort explicitly when the user cares about spend.
- Reference point: 66-item fill+verify (2 agents/item + retries, Sonnet) ≈ 12M subagent
  tokens, ~48 min.

## 9. Gotchas (field-tested, 2026-07-14)

1. **`args` can arrive `undefined`** in the script sandbox even when passed as a proper JSON
   array → first launch dies at `args.map`. Always hardcode the work-list as a default and
   treat `args` as an override (handle array AND JSON-string forms). Discovered on the
   skill-anatomy-fill run; the docs' "structured data" claim did not hold on first launch.
2. **`meta` is parsed before the body runs** — a computed meta (variable, spread, interpolation)
   fails the whole launch instantly.
3. **Null results are positional**: `pipeline` results align with the input array by index —
   map failures back via `results.forEach((r, i) => pending[i])`, don't filter first when you
   need to retry the failed items.
4. **Phase strings race**: global `phase()` state races inside pipeline/parallel — assign
   `opts.phase` per agent call instead.
5. **Verifier needs the executor's claims**: pass `JSON.stringify(res)` into the verify prompt;
   a verifier that only re-reads files can't challenge what was claimed vs done.
6. **Empty result ≠ failed run**: cached/completed agents may legitimately return empty —
   journal.jsonl is ground truth (see §6).
