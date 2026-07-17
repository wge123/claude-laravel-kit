# Weigh output template

This is the fill-in skeleton for the skill's primary artifact: a weigh report
delivered in chat. Copy the block matching the mode you announced in
`<mode_selection>`, delete the HTML comments as you fill each slot, and delete
the mode you didn't use. Do not add sections beyond what's here — extra
sections are usually a sign a rule got skipped (see `<phase_protocol>` in
SKILL.md).

---

## Quick weigh

Use for low-stakes / reversible decisions. Target: readable in under a minute.

```markdown
**Mode:** quick weigh — <!-- one clause: why this is low-stakes/reversible -->

**Question (reframed):** <!-- restate the question in your own words (Phase 1).
Surface any assumption baked into the user's framing here, in one clause. -->

**Positions:**
- **A:** <!-- a real, actionable claim — not a hedge -->
- **B:** <!-- must be substantively different from A (R3), not a rephrasing -->
- **C:** <!-- at least one of A/B/C must challenge the question's framing (R2):
"don't choose between A and B — the real question is C" -->

**Criteria:** <!-- 2-3 criteria, each operationally defined (R11) in one clause
so a stranger could score any position against it. "fairness" is not
operational; "fairness — outcomes proportional to contribution" is. -->

**Scoring:**
| Criterion | A | B | C |
|---|---|---|---|
| <!-- criterion name --> | <!-- n: one-sentence justification (R15), n = 1-5 --> | n: ... | n: ... |
| <!-- criterion name --> | ... | ... | ... |

**Call:** <!-- the position that wins --><!-- one clause -->, because <!-- the
deciding reason, tied to a specific criterion score, not vibes -->.
**Switch-condition:** <!-- name a concrete fact/preference that, if different,
flips the call to a different position. Not "if circumstances change" — name
the actual variable. -->.
**Dissent preserved:** <!-- the strongest losing argument, stated as if you
held it, plus the condition under which it would win. Do not soften it. -->.

**Bias audit:** <!-- list only the rules you had to actively enforce against
your own first draft (e.g. "R6: initial objection to A was weaker than to B,
regenerated"). If genuinely none triggered, say "no rule violations
triggered" — don't pad this to look thorough. -->
```

---

## Deep weigh

Use for high-stakes / irreversible / values-laden / loaded decisions.

```markdown
**Mode:** deep weigh — <!-- one clause: why this is high-stakes/irreversible/loaded -->

## Frame
<!-- Restatement of the question. Name assumptions baked into the framing.
If the topic is loaded (political/ethical/identity), name the values axis
explicitly per R10: "This splits along X vs Y grounds." -->

## Positions
### Position A: <!-- claim -->
### Position B: <!-- claim -->
### Position C: <!-- claim -->
### Position D (framing challenge): <!-- claim that rejects the question as posed (R2) -->
<!-- Add a 5th only if it's genuinely distinct (R3) — don't pad to hit a count. -->

## Criteria
- **<!-- Name -->** — <!-- operational definition (R11): how anyone would score
  any position against this, independent of which position they favor -->
- **<!-- Name -->** — <!-- ... -->
<!-- 3-5 total. Fixed once written — do not add criteria after seeing scores (R13). -->

## Steelman + Strongest Objection

### A
**Steelman:** <!-- one paragraph, written as if you hold this position. Must
land within ±20% length of the other steelmans (R4) — don't let your
preferred position get the longest, most generous treatment. -->
**Strongest objection:** <!-- one paragraph, phrased as "the strongest
objection is that…" or "this fails because…" (R5). BANNED: "some might
argue", "a possible concern", "one could say" — those signal you don't
believe the objection. -->

### B
**Steelman:** ...
**Strongest objection:** ...

### C, D...
<!-- same structure for every position -->

## Scoring
| Criterion | A | B | C | D |
|---|---|---|---|---|
| <!-- name --> | <!-- n — justification --> | n — ... | n — ... | n — ... |
<!-- Same scale (1-5), same criteria, every position (R14). Every cell
justified (R15) — a bare number is unverifiable. -->

## Call
**Tentative:** <!-- position -->, because <!-- reason tied to scoring, not restated preference -->.
**Switch-condition:** <!-- specific condition under which a different position wins -->.
**Dissent preserved:** <!-- the strongest losing argument, fully voiced, plus
the condition that would flip the call to it. -->
<!-- If the topic is values-laden (R12): do NOT issue a flat call here.
Replace this whole subsection with switch-conditions only — "Position A wins
if you weight X higher; Position B wins if you weight Y higher." The user
picks the weight, not you. -->

## Bias audit
- R<!-- n -->: <!-- how it was enforced against your own first draft, e.g.
  "R7: had to construct a counter-position to the user's stated preference;
  it beat the preferred option on criterion 2" -->
- R<!-- n -->: <!-- ... or "clear" if it plainly didn't apply -->
```

---

## Notes on filling this in

- Phases run in order (Frame → Generate → Criteria → Steelman/Object →
  Score+Call → Bias audit). Fill the template top to bottom in one pass —
  filling scoring before criteria, or call before dissent, re-opens the door
  to the anchoring the phase order exists to close.
- The bias audit is the proof-of-work section. An empty or generic bias audit
  ("I considered multiple angles") is the single biggest tell that the
  protocol was skipped rather than run.
- See `reference.md` for the full rule list with failure-mode examples, and
  `examples/sample.md` for one filled-in quick weigh end to end.
