---
name: workflow-creator
category: Prompting & meta
description: Author, validate, launch, and save dynamic workflow scripts that orchestrate subagents at scale (Workflow tool). TRIGGER when the user says "create/make/write a workflow", "turn this into a workflow", "orchestrate this with subagents", wants a repeated multi-agent process saved as a /command, or asks to fix/edit/resume an existing workflow script. DO NOT TRIGGER for merely running an existing saved workflow (/deep-research, /skill-anatomy-fill — just run it), or for tasks a few Agent-tool subagents cover without scripted orchestration.
---

# Workflow Creator

Author dynamic workflow scripts: JavaScript that the workflow runtime executes in the
background, fanning tens-to-hundreds of subagents while the conversation stays free and only
the final structured result returns. You (the session model) design and advise; the agents in
the script execute.

**Opt-in rule**: workflows spawn many agents and consume real tokens. Only author-and-launch
when the user asked for a workflow (this skill triggering = that ask), ultracode is on, or a
skill instructs it. A hesitant ask gets a scale estimate first.

## Authoring loop

1. **Scout inline first.** The script cannot touch the filesystem — discover the work-list
   BEFORE authoring (ls/Glob/Grep the targets, count them). Hybrid is the norm: cheap inline
   recon, then the workflow pipelines over the discovered list.
2. **Pick the shape.** One phase per distinct kind of work. Default composition:
   executors fan out per item → independent verifiers gate each result → bounded
   retry-with-feedback. See reference.md §5 for the pattern catalog (judge panel,
   loop-until-dry, multi-modal sweep, adversarial refuters).
3. **Write the script from template.md.** Non-negotiables:
   - `meta` is a pure literal; phase titles match `opts.phase` strings exactly
   - schemas on every agent whose result the script consumes — never parse prose
   - prompts self-contained (absolute paths, rubric, "final message is data, not prose")
   - work-list hardcoded with `args` as override (`Array.isArray(args)` guard) — args can
     arrive undefined on launch
   - `pipeline()` by default; barriers only for genuine cross-item stages (reference.md §4)
   - handle `null` agent results positionally; bound retry loops; return `unresolved`, never
     silently drop
   - no `Date.now()` / `Math.random()` / argless `new Date()`; plain JS, no TS syntax
4. **Validate before launching**: `scripts/validate.sh <script.js>` catches the deterministic
   launch-killers (computed meta, banned calls, bare-args, TS syntax, real syntax errors).
   For an inline `script` param, write it to the scratchpad first and validate that file.
5. **Estimate scale, then launch.** Tell the user roughly how many agents and that `/workflows`
   watches progress. Reference point: 66 items × (fill+verify+retries) ≈ 166 agents, ~12M
   subagent tokens, ~48 min. For big unknowns, trial-slice first (one directory, not the repo).
6. **Monitor without polling.** Completion arrives as a task-notification; schedule a long
   fallback wakeup (1200s+) only. On failure or weird output, Read `<transcriptDir>/journal.jsonl`
   before diagnosing — it holds every agent's actual return value.
7. **Iterate via the persisted script.** Every run writes its script to a file and returns the
   path — Edit that file and relaunch with `{scriptPath, resumeFromRunId}`; unchanged agent()
   calls replay from cache.
8. **Offer to save** when the run is repeat-worthy: `/workflows` → `s`, or write to
   `.claude/workflows/<name>.js` (project) / `~/.claude/workflows/<name>.js` (personal).
   Saved workflows run as `/<name>` and take `args`.

## Model & cost routing

Agents inherit the session model — usually correct. Route explicitly when the user names roles
("sonnet as executors") or a stage is mechanical (`model: 'sonnet'`, `effort: 'low'`) vs
judgment-heavy (leave inherited). Respect the user's `/config` workflow size guideline if set;
`budget` (from a "+Nk" directive) is a hard ceiling — guard loops with `budget.total &&`.

## Bundled resources

- **template.md** — copyable script skeleton (meta, schemas, prompt builders, the three core
  patterns) with a slot-filling checklist. Start every new script from it.
- **reference.md** — full API surface, runtime limits, pipeline-vs-barrier decision rule,
  quality-pattern catalog, resume/save/cost mechanics, and field-tested gotchas. Read §2+§4
  before writing any non-trivial script; §9 when a run misbehaves.
- **examples/sample.md** — one complete authored workflow (broken-link fixer) showing the
  expected end-to-end output shape, including the scale estimate given to the user.
- **scripts/validate.sh** — run against every script before launch; exits non-zero with
  concrete FAIL lines.
