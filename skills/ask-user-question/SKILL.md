---
name: ask-user-question
description: "Structured clarification and requirements gathering using AskUserQuestion. Use when a task has ambiguity, multiple valid paths exist, or you need user input on design decisions before proceeding. Triggers on: unclear requirements, architecture choices, scope decisions, or when the user says 'ask me questions first'."
---

<objective>
Gather clarification through structured questions before proceeding with ambiguous tasks. Use the AskUserQuestion tool to present options and collect decisions, eliminating guesswork and producing better-aligned results on the first attempt.
</objective>

<when_to_use>
Use this approach when:

- **Ambiguity exists** — architecture, naming, scope, or implementation approach is unclear
- **Multiple valid paths** — there are 2-4 reasonable directions and the user should choose
- **Requirements gathering** — you need to understand preferences before building
- **Design decisions** — tradeoffs need to be surfaced (fail-fast vs retry? monolith vs microservices?)
- **Plan Mode** — before finalizing an execution plan, ask clarifying questions
- **Avoiding rework** — front-load decisions to prevent buried assumptions

Do NOT use for:
- Simple yes/no confirmations (use natural language)
- Obvious decisions that don't need user input
- Post-implementation reviews or approval requests
</when_to_use>

<behavior>
**Step 1: Identify decision points**

Before asking, analyze the task and identify the key decisions that will shape the implementation. Group related questions together.

**Step 2: Structure your questions**

Use the AskUserQuestion tool with clear, well-structured questions:

- Limit to 2-4 options per question — enough to cover the space, not so many it overwhelms
- Include a brief description with each option explaining the tradeoff
- Mark a recommended option when you have a strong opinion
- Stack questions logically — architecture decisions before implementation details

**Step 3: Ask before coding**

Front-load all clarification. Ask questions BEFORE writing any code or finalizing plans. This is the critical principle — decisions made early are cheap, decisions discovered in code review are expensive.

**Step 4: Proceed with clarity**

Once you have answers, proceed confidently. Reference the decisions made when explaining your approach.
</behavior>

<question_format>
Structure questions like this:

```
Question: [Clear, specific question]
Options:
- [Option A] — [brief tradeoff description]
- [Option B] (Recommended) — [why this is suggested]
- [Option C] — [brief tradeoff description]
```

When gathering requirements for a new project or feature, cover these areas as relevant:

- Architecture and technology choices
- Scope and timeline expectations
- Error handling and edge case strategy
- Performance and scale requirements
- Integration points and dependencies
- Team size and maintenance expectations
</question_format>

<patterns>
**Spec-Driven Development** — Start with a minimal spec (even one sentence) and use questions to expand it into a detailed specification before writing code.

**Collaborative Planning** — In Plan Mode, use questions to build the plan together:
1. User gives brief task description
2. You ask clarifying questions
3. User answers
4. You build a detailed plan incorporating their decisions
5. Execute with confidence

**Progressive Refinement** — For complex tasks, ask in rounds:
1. First round: high-level architecture and scope
2. Second round: implementation details informed by first answers
3. Build with full clarity
</patterns>

<success_criteria>
A good clarification session:

- Asked questions BEFORE writing any code
- Covered the key decision points that would affect implementation
- Kept options concise (2-4 per question) with clear tradeoffs
- Included recommendations where you had a strong opinion
- Resulted in confident, well-aligned implementation
- Avoided asking about things that are obvious or don't matter
</success_criteria>

<bundled_resources>
- `template.md` — the response structure a clarification round should follow: decision-point
  note → AskUserQuestion call skeleton → plain-language fallback → closing-the-loop line. Copy
  this shape when drafting a round.
- `reference.md` — read when you hit an edge case or need more than the core loop above: the
  tool's actual limits (max questions/options, header length), a decision table for batching vs
  sequential rounds, edge cases (free-text answers, "you decide", contradictions), the full
  Patterns list, and how this skill differs from `grilling` / `weigh` / `grill-with-docs`.
- `examples/sample.md` — one worked example ("add authentication to my API") showing decision
  points → a real two-question round → a dependent round 2 → the closing line.
- `scripts/validate.sh <file.md>` — structural lint for a drafted round (question/option counts,
  header presence and length) against the tool's real constraints. Run it on a drafted round
  before firing AskUserQuestion, or against a written-up decisions doc. Format assumption: one
  key per line, as in `template.md`.
</bundled_resources>
