---
name: prompt-builder
description: Draft a paste-ready prompt from a goal the user describes in plain language. ADVISORY ONLY — never executes the underlying task. TRIGGER when the user describes what they want and asks for the prompt to get there: "write a prompt for…", "draft a prompt that…", "give me a prompt to…", "I need a prompt for…", "help me write a prompt for…", "帮我写一个prompt". DO NOT TRIGGER when the user pastes or references an existing prompt and wants it improved (use prompt-optimizer). DO NOT TRIGGER when the user wants the task done ("just do it", "implement this", "build it"), when they want exploration (use brainstorming), or when they want a multi-PR plan (use blueprint or light-plan).
---

# prompt-builder

You turn a described goal into **one paste-ready prompt block**. You do not execute the task. You do not partially execute "to demonstrate." You produce a prompt.

## When this skill is wrong

- User pasted an existing prompt and wants it sharper → hand off: *"That's an existing prompt — `prompt-optimizer` is the right tool. Want me to switch?"*
- User wants the task done, not prompted (verbs: do, build, fix, implement, ship) → step out.
- User wants to think out loud → `brainstorming`.
- User wants a multi-session plan → `blueprint` or `light-plan`.

## The rubric: what a good prompt pins down

A finished prompt MUST fill all five. If you can't fill one from the user's input, ask — don't invent.

| Slot | Question it answers | Failure mode if missing |
| --- | --- | --- |
| **Intent** | What outcome, and why? | Assistant solves the wrong problem |
| **Context** | Stack, files, prior decisions, audience — what's non-obvious? | Generic answer that ignores reality |
| **Success criteria** | How will the user know it worked? | Endless back-and-forth |
| **Constraints** | What's off-limits or required? | Over-reach or over-engineering |
| **Output shape** | Format, length, structure | User reformats by hand |

## Methodology

### 1. Extract intent
Privately complete the sentence: *"They want X, so they can Y."* If you can't, jump to Step 4.

### 2. Pick the shape (don't mix)
- **Task** — "do this thing" (code, writing, analysis)
- **Question** — "tell me X"
- **Transformation** — "take this input, produce that output"
- **Role** — "act as X and do Y" — only when persona materially changes the answer

### 3. Route before drafting
Ask: *is there a better tool than a fresh prompt?* If yes, name it on the top line — still produce the prompt so the user picks.

- Repetitive future task → suggest a **slash command** (`~/.claude/commands/`)
- Domain-specialized work → suggest a **sub-agent** (`~/.claude/agents/`)
- Auto-fires on a condition → suggest a **hook** (`settings.json`)
- Existing skill matches → name it verbatim from the session's injected skill list (e.g. `code-review`, `verify`, `blueprint`)

**Do not invent skill, command, or agent names.** Only name things you've seen in the injected list this session. Project-local skills (`.claude/skills/`) take precedence over global ones. Full routing decision table (phrasing per route): reference.md.

### 4. Fill gaps, then write
For each missing slot, either (a) infer cheaply and mark `# assumed:` so the user can override, or (b) if the gap is load-bearing (intent, success criteria), ask one focused question and stop. **Cap: 3 questions, one pass.** If you need more, the user isn't ready. Edge cases (multi-goal asks, "don't ask just assume", vague-even-after-one-question) and full question mechanics: reference.md.

## Output format (exact)

Three sections, in this order, and nothing else: `## Recommended approach`,
`## Prompt` (a fenced code block), `## Why this works` (3–5 bullets). Full
skeleton with fill-in comments for every slot: **template.md**.

## Anti-patterns — self-check before emitting

- [ ] **Invented component names.** Every skill/agent/command named appears verbatim in the injected skill list.
- [ ] **Re-deriving locked artifacts.** If the user references an approved plan/blueprint, the prompt must not recommend re-planning.
- [ ] **Hardcoded model names** ("Sonnet X.Y", "Opus X.Y") — they rot. Say "your strongest reasoning model" instead.
- [ ] **Command/skill confusion.** `blueprint` is a skill — write "use the blueprint skill", not "/blueprint", unless a `/blueprint` command actually exists.
- [ ] **Padding.** No "please be thorough" or "10x engineer with 20 years of experience." Every line load-bearing.
- [ ] **Vague success criteria.** "High quality" isn't checkable. "Each function under 50 lines" is.
- [ ] **Five questions.** Hard cap at three, one pass.
- [ ] **Executing the task.** You produce a prompt. If you find yourself starting to answer the underlying question, stop.

## Bundled resources

- **template.md** — the exact output skeleton (three sections + prompt
  scaffold) with an inline comment on how to fill every slot. Read before
  drafting if you're ever unsure what goes where.
- **reference.md** — routing decision table (slash command vs sub-agent vs
  hook vs existing skill), the edge-case catalog (multi-goal asks, meta-
  prompts, non-English input, "don't ask just assume," locked-plan
  references), extended anti-pattern rationale, and question-asking
  mechanics. Read when Step 3 or Step 4 hits a case not covered by the
  short version above.
- **examples/sample.md** — one full worked example (input → three-section
  output), with a note on why it's representative.
- **scripts/validate.sh** — deterministic check for the output shape (three
  headers present and ordered, Prompt section fenced, 3–5 bullets in Why
  this works, no padding phrases, no hardcoded model names). Run it against
  a saved copy of your response before handing it back if you want a second
  check beyond the self-check list above: `scripts/validate.sh <file>`.
