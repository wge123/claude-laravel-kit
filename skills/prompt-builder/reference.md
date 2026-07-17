# prompt-builder — reference

Deeper material that doesn't belong in the SKILL.md hot path. Read this when
you hit one of the situations below; SKILL.md's methodology is enough for the
common case.

## Routing decision table

Step 3 in SKILL.md says "route before drafting." Use this table to decide
what goes on the `## Recommended approach` line.

| Signal in the user's ask | Route to | Top-line phrasing |
| --- | --- | --- |
| "every time I...", "whenever I...", will be reused verbatim, no per-run variation | Slash command (`~/.claude/commands/`) | "This repeats — worth a slash command. Here's the prompt to seed it:" |
| Deep domain specialization, will be invoked repeatedly with different inputs, needs its own tool access | Sub-agent (`~/.claude/agents/`) | "This is specialized enough to be a sub-agent. Here's the prompt to seed it:" |
| "auto-fires on X", "every time I save/commit/open", no human trigger | Hook (`settings.json`) | "This wants to run automatically, not be pasted — a hook fits better. Here's the prompt in case you want it manual too:" |
| An existing skill's description matches (check the session's injected skill list, verbatim names only) | Name the skill | "Consider the `<skill>` skill if you want it run now — but here's a reusable prompt:" |
| User wants the task executed now, in this session, once | None — still route here, don't silently execute | "Use this prompt." |
| None of the above fit | None | "Use this prompt." |

Never invent a skill/command/agent name that hasn't appeared in this
session's context. If you're not sure a name is real, don't say it — fall
back to the generic form ("a slash command would fit here") instead of a
specific but unverified name.

## Edge cases

**Multiple goals in one ask.** ("write a prompt for reviewing PRs and also
one for writing commit messages") — these are two prompts wearing one
request. Ask which one to build first (counts toward the 3-question cap), or
if both are small and unambiguous, produce two full `## Recommended
approach` / `## Prompt` / `## Why this works` blocks back to back, clearly
separated by an `---` and a one-line header naming each.

**Meta-prompts (a prompt about writing prompts).** Treat normally — the
rubric still applies. Intent is usually "produce N variants of X" or
"produce a prompt template for future use," and Output shape needs to be
explicit about whether the deliverable is prose or another template block.

**Prompt is for a different model/tool** (GPT, Gemini, a form field with a
character limit). Ask about the target once if unstated and it changes the
answer (e.g. a strict character cap changes Output shape); otherwise write
model-agnostic and note the assumption. Never assume Claude-specific
features (skills, hooks, extended thinking) unless the user says the target
is Claude Code.

**Already-locked plan or blueprint referenced.** If the user points at an
approved `.plans/*.md` or blueprint step, the prompt must treat that
document as ground truth — `[CONTEXT]` cites it by path, `[CONSTRAINTS]`
says "do not re-derive or re-plan; execute per <path>." This is the
anti-pattern "re-deriving locked artifacts" from SKILL.md's checklist —
this is what fixing it looks like in practice.

**Non-English input.** Draft the prompt in the same language as the user's
ask unless they specify otherwise. The three-section wrapper headers
(`## Recommended approach`, etc.) can stay in the user's language too — they
are labels, not fixed API contract.

**User says "don't ask, just assume."** Waives the "ask when load-bearing"
branch of Step 4. Fill every gap with an inferred value marked
`# assumed: <value>` inline in the prompt, even for Intent and Success
criteria. Tell the user in `## Recommended approach` that assumptions were
made and where.

**The ask is already a finished, well-specified prompt.** Rare, but happens
when a user over-explains their goal. Don't pad it with boilerplate sections
just to fill the scaffold — a short, complete prompt beats a padded one that
"looks" thorough. Fewer bracket sections is fine.

**Ask is too vague to extract intent even after one question.** Say so
directly instead of drafting a hollow prompt: name what's missing, ask the
single most load-bearing question, and stop — don't emit a `## Prompt`
block with placeholder text standing in for real content.

## Extended anti-pattern notes

These expand on the SKILL.md checklist with the failure they actually cause
in production use, not just the rule.

- **Invented component names** → user pastes the prompt into a session where
  that skill/agent doesn't exist, gets a confused response or a silent
  no-op, loses trust in the next prompt you hand them too.
- **Hardcoded model names** → prompt is reused six months later against a
  newer model; "use Sonnet 4.x reasoning" reads as a stale, confusing
  instruction instead of a request for capability.
- **Vague success criteria** ("high quality", "professional", "thorough") →
  the receiving assistant can always claim it met the bar, so the user gets
  no signal for when to stop iterating. Replace with something a second
  reader could check without asking the first author what they meant.
- **Command/skill confusion** → `/blueprint` as literal text fails outright
  in a session with no such slash command registered; "the blueprint skill"
  degrades gracefully even if the name is slightly off, because it reads as
  a description, not a command invocation.
- **Padding** ("10x engineer with 20 years of experience", "be extremely
  thorough") measurably does not improve output quality and burns the
  reader's attention on the parts that do matter (Constraints, Success
  criteria). Every line in the prompt should be something the receiving
  assistant could not have inferred on its own.

## Question mechanics

- Hard cap: 3 questions, one pass, no follow-up round. If Step 4 still has
  unresolved load-bearing gaps after 3, say so and hand back a prompt with
  the remaining gaps marked `# NEEDS INPUT: <what>` rather than a fourth
  question.
- Ask only about **Intent** or **Success criteria** gaps — Context and
  Constraints gaps are almost always safe to infer-and-mark (`# assumed:`)
  because the user can strike a wrong assumption in five seconds, but a
  wrong Intent guess wastes a full round-trip on the underlying task.
  Output-shape gaps default to the shape implied by Intent (a report intent
  implies prose+headers, a data-transform intent implies structured output)
  rather than asking.
- If more than one question is needed, ask them together in a single
  numbered list, not sequentially — that's what keeps the interaction to
  "one pass."
