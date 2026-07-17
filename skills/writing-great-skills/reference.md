# Reference — decision procedures and audit checklist

Operational companion to [`GLOSSARY.md`](GLOSSARY.md). The glossary defines each term;
this file is what to *do* with them — decision tables for authoring, and a detection
checklist for reviewing a skill someone else (or past-you) wrote. Read this when
drafting a new skill's structure, or when auditing an existing `SKILL.md` against these
principles.

## Invocation decision

Walk these questions in order; stop at the first one that resolves it.

| Question | If yes | If no |
|---|---|---|
| Does the agent need to reach this skill on its own, without the user typing its name? | model-invoked: keep `description` | ask the next question |
| Does another skill need to invoke this one? | model-invoked: keep `description` | ask the next question |
| Will a human always be the one who decides to fire it? | user-invoked: set `disable-model-invocation: true` | default to model-invoked — undiscoverable-but-needed is the more expensive mistake |

If you're accumulating several user-invoked skills the human has to remember, that's
**cognitive load** piling up — the fix is a **router skill**, not making each one
model-invoked (that just trades cognitive load for context load across every one of them).

## Information hierarchy placement

For each piece of content you're about to write, place it at the highest rung that
*every* invocation actually needs — and no higher:

| Content is... | Needed by... | Rung |
|---|---|---|
| An ordered action with a completion criterion | every run | in-file step |
| A rule/fact/definition every branch consults | every run | in-file reference |
| A rule/fact/definition only some branches need | some runs | disclosed reference (sibling `.md`, pointed to) |
| Material with no dependency on this skill's identity (could be reused by any skill) | varies | external reference (plain file, no frontmatter) |

The test that catches misplacement: **branching**. If a piece of content is behind a
pointer but every branch reads it anyway, inline it — the pointer is pure overhead. If
a piece of content is inline but only one branch out of several ever touches it, disclose
it — every other branch is paying context load for a paragraph it never uses.

## Failure-mode audit checklist

Definitions live in the glossary; this is how to *catch* each one while reading a
`SKILL.md` top to bottom.

- **Sprawl** — does the file still read in one sitting? If you lose the thread partway
  through, count the headings that are reference rather than steps — those are your
  disclosure candidates.
- **Duplication** — grep the file (mentally or literally) for a meaning stated twice.
  Telltale: two headings that could be merged without losing information, or a
  description clause that restates something the body already says.
- **Sediment** — for each paragraph, ask "would I add this today, cold, with no history
  attached?" If the honest answer is "it's here because it was here," it's sediment —
  cut it, don't just leave it because removing feels riskier than it is.
- **No-op** — for each sentence, the literal test: delete it, would the agent's behavior
  on a real run actually change? If not, it's paying tokens to say nothing. A weak
  leading word ("be thorough") usually fails this test where a strong one ("relentless")
  passes it.
- **Negation** — scan for "don't", "never", "avoid", "do not". Each one needs a positive
  target stated in the same breath ("never write verbose comments" → "write one-line
  comments"). A bare prohibition with no positive pole is a rewrite candidate, not just
  a style nit — it primes the very behavior it's banning.
- **Premature completion** (steps-only) — for each step, ask: is the completion
  criterion something the agent can check, or does it have to *feel* done? Vague
  criteria ("understand the codebase") are the bug; visible post-completion steps are
  only the amplifier. Fix the criterion first — it's local and cheap. Only split the
  sequence (hide the next steps behind a hand-off) if you've sharpened the criterion
  and still observe the rush.

## Leading-word bank

Candidates worth reaching for before you spell a concept out in a full clause. Each one
already carries pretrained weight — using it costs one token where the spelled-out
version costs a sentence. Not exhaustive; the discipline transfers to any domain.

| Word | Compresses |
|---|---|
| _tracer bullet_ | a thin, real, end-to-end slice built first to prove the path works, before fleshing out the rest |
| _spike_ | a throwaway timeboxed exploration to answer one unknown, not meant to survive |
| _smoke test_ | the minimal check that catches "it's completely broken," not full correctness |
| _happy path_ | the one flow you get working first, deliberately deferring edge cases |
| _blast radius_ | how much breaks if this change is wrong — scopes how careful to be |
| _red / green_ | binary observable state of a test or check — no adjectives needed |
| _idempotent_ | safe to run twice with the same effect as once |
| _footgun_ | a design that invites a mistake by how it's shaped, not by being undocumented |
| _bikeshedding_ | spending disproportionate debate on a low-stakes, easy-to-have-an-opinion-about detail |
| _yak-shaving_ | a chain of prerequisite side-tasks that has drifted from the original goal |

A coined term (not in this bank, not in general pretraining) can still work as a
**leading word** — but you pay its full definition once, in the glossary, to get the
same compression on every later use. Reach for an existing word first; coin only when
no existing word carries the exact distinction you need.
