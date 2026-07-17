# Reference: AskUserQuestion mechanics, edge cases, patterns

Deeper material that doesn't belong in the lean workflow core of SKILL.md. Read this when you hit
an edge case, need the full patterns list, or are deciding how to batch/sequence questions.

## Tool mechanics and limits

The AskUserQuestion tool renders as a multiple-choice UI, not free text. Design questions around
its actual constraints:

- **Up to 4 questions per call.** If you've identified more than 4 real decision points, split
  into rounds (see Progressive Refinement below) rather than cramming a 5th question in — it gets
  dropped or truncated by the UI.
- **2-4 options per question.** Below 2 there's no real choice; above 4 the picker gets noisy and
  the "just decide for me" signal weakens. If you're staring at 6 plausible options, that's a sign
  the question is really two questions, or that some options should collapse into one
  ("something else" is legitimate — see Free-text below).
- **`header` is a short label** (a few words) used as the tab/pill title in the UI — not the
  question itself. Keep it a noun phrase ("Auth Strategy"), not a restated question.
- **`multiSelect`** lets the user pick more than one option — use it only when the options are
  genuinely independent toggles (e.g. "which environments need this?"), not when they're mutually
  exclusive tradeoffs (e.g. "monolith vs microservices").
- **Free-text fallback.** The user can always type something other than the listed options. Don't
  design questions assuming the options are exhaustive — treat them as the *common* paths, and be
  ready to interpret an off-menu answer on its own terms rather than forcing it into the nearest
  option.

## Decision table: how many rounds, how to batch

| Situation | Approach |
|---|---|
| 2-4 independent decisions, none depends on another's answer | One round, one call, up to 4 questions |
| 5+ decisions | Split into rounds: architecture/scope first, implementation details second (Progressive Refinement) |
| A later decision depends on an earlier answer (e.g. "which ORM" only matters if they picked "relational DB") | Sequential rounds — don't ask the dependent question until you have the gating answer |
| One decision, high-stakes, genuinely open-ended (no good 2-4 option shape) | Don't force AskUserQuestion — ask in plain language instead |
| User already stated a preference earlier in the conversation | Don't re-ask it as a question; treat it as decided and reference it |

## Edge cases

- **User picks free text instead of an option.** Treat it as authoritative — don't push back
  toward your listed options unless it's ambiguous. If it's ambiguous, ask one plain-language
  follow-up rather than re-firing the tool.
- **User says "you decide" / "whatever you think" / picks the recommended option immediately for
  everything.** Stop asking. Proceed with your recommendations and state the assumption inline
  ("Going with Postgres + Prisma since you deferred on stack") so it's still visible and
  correctable, but don't keep interrupting with more rounds.
- **Answers contradict each other** (e.g. picked "no auth needed" in round 1, then "OAuth vs
  session cookies" context resurfaces in round 2). Surface the contradiction in plain language,
  don't silently pick one — this is exactly the kind of buried assumption the skill exists to
  prevent.
- **Task turns out simpler mid-round** (round 1 answers make round 2's planned questions moot).
  Skip the now-irrelevant questions rather than asking them anyway for completeness.
- **Non-technical stakeholder.** Trade implementation-detail options ("REST vs GraphQL") for
  outcome-framed options ("should other teams be able to pull this data automatically, or is a
  manual export fine?"). Same tool, translate the tradeoff to the audience.
- **Mid-implementation discovery of a new fork.** If you're already coding and hit an unanticipated
  decision point, it's still worth a quick question rather than guessing — but batch it with
  anything else you can now see, don't drip one question at a time.

## Patterns (expanded)

**Spec-Driven Development** — Start with a minimal spec (even one sentence) and use questions to
expand it into a detailed specification before writing code. Good for a task that arrives as a
single vague sentence ("add caching").

**Collaborative Planning** — In Plan Mode, use questions to build the plan together:
1. User gives brief task description
2. You ask clarifying questions
3. User answers
4. You build a detailed plan incorporating their decisions
5. Execute with confidence

**Progressive Refinement** — For complex tasks, ask in rounds:
1. First round: high-level architecture and scope (the decisions that would force a rewrite if
   gotten wrong)
2. Second round: implementation details informed by first answers
3. Build with full clarity

Round 1 should never contain a question whose relevance depends on round 1's own answers — that's
what round 2 is for.

## How this differs from adjacent skills

- **`grilling`** — one-at-a-time free-form Socratic interview to stress-test a plan that already
  exists. This skill batches structured multiple-choice questions to *establish* the plan's
  decisions before one exists. If the plan is already written and you want it attacked, use
  `grilling`; if you're gathering the inputs to write the plan, use this skill.
- **`weigh`** — structured debate to reach a recommendation Claude itself commits to, used when
  Claude is being asked to decide. This skill is for when the *user* should decide and you're
  surfacing the options, not converging on your own single answer.
- **`grill-with-docs`** — `grilling` plus ADR/glossary capture. Same relationship to this skill as
  `grilling`.

## Anti-patterns

- Asking a question with an obvious answer just to "be thorough" — burns the user's attention
  budget and trains them to skim/ignore future questions.
- Asking about something with only one real option (there's no tradeoff to surface).
- Asking after starting implementation instead of before — the whole value is front-loading.
- Piling all decisions into one giant question with 8 options instead of splitting into 2-3
  focused questions.
- Re-asking something the user already answered earlier in the conversation.
