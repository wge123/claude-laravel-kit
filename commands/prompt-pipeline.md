---
description: Draft a prompt from a goal, then improve it — two-subagent pipeline with fresh context between stages
argument-hint: "<goal or rough prompt idea>"
allowed-tools: Agent, Bash, Read, Write
---

You are running the prompt pipeline for: `$ARGUMENTS`

The pipeline has two stages, each in its own sub-agent so context resets cleanly between them (sub-agents always start with a fresh context window — that's the "compact/clear" the user can't trigger any other way programmatically). The final polished prompt is saved automatically to `~/.prompts/`.

## Setup

Before Stage 1, derive the working paths via Bash:

- `TS=$(date +%Y%m%d-%H%M%S)`
- `SLUG=` — a kebab-case slug (max 40 chars) derived from `$ARGUMENTS` (strip punctuation, lowercase, replace whitespace with `-`, truncate)
- `TEMP_PATH=/tmp/prompt-pipeline-${TS}.md` — Stage 1 draft (temporary)
- `FINAL_PATH=~/.prompts/${TS}-${SLUG}.md` — Stage 2 polished result (permanent)
- `mkdir -p ~/.prompts` so the save target exists

## Stage 1 — Build

Use `TEMP_PATH` from setup.

Spawn a sub-agent (subagent_type: `general-purpose`) with this prompt:

> You are the **build stage** of a prompt pipeline. The user's goal is: `$ARGUMENTS`
>
> Apply the `prompt-builder` skill methodology (rubric: Intent, Context, Success Criteria, Constraints, Output Shape — see `~/.claude/skills/prompt-builder/SKILL.md` if you need the full reference).
>
> Produce a paste-ready prompt that fills all five rubric slots. Mark inferred slots with `# assumed:` so the next stage can audit them. Do not ask clarifying questions — make the calls yourself.
>
> **Write the result** to `<TEMP_PATH>` using the Write tool. The file should contain ONLY the prompt block (no commentary, no "## Why this works" section). The optimizer stage will read this file as-is.
>
> Report back: the temp path, and one sentence on the load-bearing assumption you made.

Wait for Stage 1 to complete before Stage 2.

## Stage 2 — Optimize

Spawn a second sub-agent (subagent_type: `general-purpose`) with this prompt:

> You are the **optimize stage** of a prompt pipeline. A first-pass prompt was drafted by another agent and saved to `<TEMP_PATH>`. **Read that file first.**
>
> Apply the `prompt-optimizer` skill methodology (see `~/.claude/skills/prompt-optimizer/SKILL.md` if you need the full reference). Audit each rubric slot (Intent / Context / Success Criteria / Constraints / Output Shape) as strong / weak / missing. Fix the load-bearing weaknesses. Strip padding. Pin output format. Resolve `# assumed:` markers where you can infer better defaults; leave them when you genuinely can't.
>
> Do not ask clarifying questions — emit best-effort output.
>
> **Write the final polished prompt** to `<FINAL_PATH>` using the Write tool. The file should contain ONLY the prompt block (no diagnosis, no change table, no commentary) — it's meant to be `cat`-able straight into another tool.
>
> Report back using the prompt-optimizer output format: Diagnosis, Recommended approach, Rewrite, What changed and why. Also confirm the file was written.

Wait for Stage 2 to complete.

## Stage 3 — Deliver

Present the final result to the user in this shape:

```
## Final prompt
<the Stage 2 rewrite, in a fenced code block — paste-ready>

## Pipeline summary
- **Saved to:** <FINAL_PATH>
- **Build stage assumption:** <one line from Stage 1>
- **Optimize stage changes:** <one line summary of Stage 2's "What changed and why" table>
- **Stage 1 draft (temp):** <TEMP_PATH> — delete with `rm <TEMP_PATH>` if you don't need it
```

Then clean up the temp file: `rm <TEMP_PATH>` (best-effort; ignore failure).

Do not echo the intermediate draft. Do not re-explain the rubric. The user wants the polished prompt and a one-paragraph trail of what happened.

## Notes

- Each sub-agent runs in a fresh context window, so Stage 2 isn't biased by Stage 1's reasoning — it sees only the saved file. This is the closest thing to `/compact` between steps that Claude Code exposes.
- If Stage 1 fails to write the file, abort and report the error — do not fall back to running Stage 2 from inferred content.
- If `$ARGUMENTS` already looks like a complete prompt (has bracketed sections, success criteria, etc.), skip Stage 1, save the user's input to the temp file, and go straight to Stage 2.
- The final save target is always `~/.prompts/`. If the user wants to change it, edit `FINAL_PATH` at the top of this file.
