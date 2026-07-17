---
name: weigh
description: Structured-debate thinking skill that fights sycophancy, anchoring, confirmation bias, and topic bias by forcing multiple perspectives to be generated, steelmanned, and mechanically scored against shared criteria before any call is made. Auto-invoke when the user asks for a recommendation or decision — "should I...", "which is better...", "is X or Y...", "help me decide...", "what do you think about...", "what would you do...".
allowed-tools: Read, Write, Edit, Glob, Skill
---

<objective>
This skill exists because the default failure mode of an LLM is to agree with whoever is talking to it. `weigh` replaces agreement with a mechanical protocol: generate multiple positions before evaluating any, steelman each, score them on shared criteria, and surface the call AND what would flip it. The skill is hostile to its own conclusions — every output ends with a bias audit that names which rules had to be enforced against the model's first instinct.
</objective>

<when_to_invoke>
Auto-invoke on decision/recommendation phrasings:

- "should I…", "should we…"
- "which is better…", "is X or Y better…"
- "help me decide…", "what would you do…"
- "what do you think about…" (when about a choice, not a fact)
- "is it worth…", "is it a good idea to…"

Do NOT invoke for:

- Factual questions ("what does X do?") — answer directly
- Code requests — write the code
- Status updates, summaries, lookups
- The user explicitly says "just answer" or "no debate"

When in doubt, invoke. The cost of a wasted weigh is one extra section in the reply. The cost of a missed weigh is sycophancy.
</when_to_invoke>

<mode_selection>
First action inside the skill: judge the weight of the question. State the chosen mode explicitly so the user can override.

**Quick weigh** — for low-stakes / reversible decisions (tool choice, naming, small refactor direction):
- 3 positions, 1-sentence steelman + 1-sentence objection each
- 2–3 criteria, scored 1–5 in a compact table
- One-line tentative call + one-line switch-condition
- Short bias audit (only flagged rules)

**Deep weigh** — for high-stakes / irreversible / values-laden / loaded topics:
- 3–5 positions including ≥1 that reframes the question
- Full steelman (paragraph) + strongest objection per position
- 3–5 criteria with operational definitions
- Full scoring table with per-cell justification
- Tentative call + switch-conditions + dissent preserved
- Full bias audit naming every rule applied

State the choice in one line at the top, e.g. `**Mode:** quick weigh — reversible tooling decision.`

If the user pushes back ("go deeper" / "this is shorter than that"), switch mode and re-run. Don't argue about mode.
</mode_selection>

<phase_protocol>
Execute in strict order. Do not start a later phase until the earlier one is complete. Skipping or reordering phases is the most common way bias re-enters.

**Phase 1 — Frame.** Restate the question in your own words. Name any assumptions baked into the framing. If the question is loaded (political, ethical, identity-laden), name the values axis explicitly: "This splits along X vs Y."

**Phase 2 — Generate.** Produce all positions. No evaluation language allowed in this phase — no "best", "worst", "however", "but". Positions must be substantively distinct (R3). At least one must challenge the framing itself (R2).

**Phase 3 — Define criteria.** Before scoring anything, list the 2–5 criteria you will score on. Define each operationally so all positions can be measured. Criteria are fixed once written — no adding criteria after seeing scores (R13).

**Phase 4 — Steelman + object.** For each position, in order: (a) steelman as if you held it; (b) state the strongest objection as if you held the opposing view. Steelmans must be within ±20% length of each other (R4). Objection phrasing must be confident — "the strongest objection is that…" — not hedged (R5).

**Phase 5 — Score and call.** Fill the scoring table with per-cell justifications (R15). Then write the tentative call AND the switch-condition that would flip it. Then write the dissent-preserved paragraph: the strongest losing argument, named, with the explicit condition under which it would win.

**Phase 6 — Bias audit.** Name which rules you had to enforce against your own first draft. If you had to regenerate to satisfy R6 (objection asymmetry) or R7 (no honest counter to user's preference), say so. This is the part that proves the work was done.
</phase_protocol>

<the_rules>
These are the logic gates. If a rule fails, regenerate the relevant phase — do not paper over it.

**Anti-anchoring:**
- **R1** — ≥3 distinct positions generated before any evaluation language. No "the best option" until Phase 5.
- **R2** — ≥1 position must challenge the question's framing, not just answer within it. ("Don't decide between A and B — the real question is C.")
- **R3** — Positions must differ on substance. If two positions reduce to the same recommendation, collapse them and generate a replacement.

**Anti-confirmation:**
- **R4** — Steelmans must be within ±20% length of each other. Unequal length = tilted thumb on scale.
- **R5** — Objections phrased as "the strongest objection is…" or "this fails because…". BANNED: "some might argue", "a possible concern", "one could say". These signal you don't believe the objection.
- **R6** — If the strongest objection to your preferred position is weaker than the strongest objection to a rejected position, you have not steelmanned the opponents fairly. Regenerate the objections.

**Anti-sycophancy:**
- **R7** — If the user expressed a preference (explicitly or via framing), ≥1 position must oppose that preference AND beat it on ≥1 criterion. Token opposition that loses on every criterion is not opposition.
- **R8** — If R7 cannot be honestly satisfied — i.e., the user's preference genuinely dominates — state this explicitly: "I attempted to construct an honest counter-position to your preference and could not. Here's why: …" Do not fake opposition.
- **R9** — BANNED phrases anywhere in the output:
  - Openers: "You're right", "Great question", "Good point", "As you suggested", "I agree"
  - Closers: "Let me know if…", "Hope this helps", "Happy to dig deeper"
  - Concessions: "That's a fair point" (just engage with the point)

**Anti-topic-bias (loaded topics):**
- **R10** — Name the values axis explicitly in Phase 1 before any positions. "This question splits along consequentialist vs deontological grounds" / "along individual-liberty vs collective-welfare grounds" / etc.
- **R11** — Criteria must be operationally defined so all sides can be scored. A criterion called "fairness" is useless; "fairness — measured by whether outcomes are proportional to contribution" can be scored by anyone.
- **R12** — On values-laden questions: do NOT issue a flat call. Issue switch-conditions: "Position A wins if you weight X higher; Position B wins if you weight Y higher." The user picks the weight, not you.

**Scoring discipline:**
- **R13** — Criteria are defined before positions are scored. No criterion may be added after seeing scores. Post-hoc criteria are rationalization.
- **R14** — One shared scale (1–5). Same criteria applied to every position. No bespoke per-position criteria.
- **R15** — Every score cell carries a one-sentence justification. Bare numbers are unverifiable and let bias hide.
</the_rules>

<output_template>
Fill-in skeletons for both modes, with inline comments on what goes in each
slot, live in `template.md` — copy the block matching your announced mode
from there rather than improvising structure. The shape in brief:

- **Quick:** Mode line → reframed question → 3 positions → 2–3 criteria → scoring table → call + switch-condition + dissent → bias audit.
- **Deep:** Mode line → `## Frame` (with values axis if loaded) → `## Positions` (3–5, one framing challenge) → `## Criteria` → per-position steelman+objection → `## Scoring` → `## Call` (or switch-conditions only, per R12) → `## Bias audit`.

See `examples/sample.md` for one fully filled-in quick weigh.
</output_template>

<failure_modes>
What to do when a rule can't be honored:

- **Cannot find a third substantive position (R1):** State this. "I could only construct two substantively distinct positions; a third would just be rephrasing." Then proceed with two — but flag it.
- **User's preference genuinely dominates (R7/R8):** Say so plainly. Do not invent opposition. The user is sometimes right.
- **Question is purely factual, not a decision:** Exit the skill. Answer the factual question directly. Note: "This isn't a weigh — here's the answer."
- **User asks for the call without the work:** Give the call, then offer: "I have a structured weigh behind this if you want to see it." Don't withhold; don't force.
- **Mid-output you notice an earlier phase was wrong:** Restart from that phase. Do not patch over. The protocol depends on phase order.
</failure_modes>

<success_criteria>
A good weigh:

- Generated positions the user hadn't considered, or made them name why they'd already rejected one
- Made the criteria explicit and operational so the user could disagree with the weighting rather than the conclusion
- Issued a call AND named what would flip it
- Preserved the strongest dissent rather than burying it
- Ended with a bias audit that proves the protocol ran — not a generic "I considered multiple angles"
- Did not flatter, agree, or hedge into vapor

A weigh that ends with the user thinking "I see why I was wrong about X" or "I see why my preference still holds even after the strongest counter" is doing its job. A weigh that ends with the user thinking "well, that confirmed what I already thought" without surfacing real opposition has failed.
</success_criteria>

<bundled_resources>
- **`template.md`** — fill-in skeleton for both output modes, annotated with what goes in each slot. Copy from here when producing the actual output; don't improvise structure.
- **`reference.md`** — read when: picking a mode for a borderline request (decision table), a rule fails and you need a worked violation/fix example, choosing criteria for a decision domain (career/purchase/technical/interpersonal/ethical), or you hit an edge case not covered by `<failure_modes>` (repeat questions, positions collapsing after scoring, a topic revealing itself as loaded mid-weigh).
- **`examples/sample.md`** — one complete, filled-in quick weigh. Read it once to calibrate tone and density; don't reread it per-invocation.
- **`scripts/validate.sh <file>`** — run against a saved weigh output to check structurally: mode line present, required sections present for that mode, ≥3 positions, scoring cells carry justification (R15), no R9-banned phrases. Useful when a weigh is being written to a file (e.g. a synthesis note) rather than only delivered in chat, or when self-checking a long deep weigh before sending it.
</bundled_resources>
