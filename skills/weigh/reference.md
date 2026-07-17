# Weigh — reference

Deeper material that would bloat SKILL.md's workflow core. Read this when
you're unsure which mode to pick, need a worked example of a rule failing,
or need criteria for a decision domain SKILL.md doesn't spell out.

## Mode-selection decision table

`<mode_selection>` in SKILL.md gives the two headline categories. Use this
table when a request sits in between.

| Signal | Quick weigh | Deep weigh |
|---|---|---|
| Reversibility | Cheap to undo (rename, tool pick, one PR) | Expensive/impossible to undo (hire/fire, architecture lock-in, public statement) |
| Stakes if wrong | Annoyance, an afternoon lost | Money, relationships, health, legal exposure |
| Values involved | Single-axis (speed vs correctness) | Multi-axis, contested (fairness, autonomy, loyalty) |
| Audience | Just the user, private | Will be shown to others / used to justify a decision to a third party |
| User signal | "quick gut check", "which is faster" | "help me decide whether to", loaded political/ethical framing |

Tie-breaker: if unsure, start quick and say so explicitly ("starting with a
quick weigh — say 'go deeper' if this deserves more"). Escalating mid-thread
is cheap; a deep weigh on a trivial question reads as performative.

## Rule cheat-sheet with failure examples

Each row: what the violation looks like in a first draft, and the fix.

| Rule | Violation (what to catch) | Fix |
|---|---|---|
| R1 (≥3 positions, no eval language) | "Option A is clearly the strongest, though B and C exist" | Rewrite Phase 2 with zero adjectives: state each position as a bare claim |
| R2 (framing challenge) | All positions are flavors of "yes, choose between A and B" | Ask: "what would make this question itself wrong?" — that's your framing-challenge position |
| R3 (substantive distinctness) | Position B is "A, but do it slower" | Collapse B into A; generate a genuinely different axis for the replacement |
| R4 (steelman length parity) | Preferred position gets 4 sentences, others get 1 | Count sentences/clauses per steelman before finalizing; pad or trim to match |
| R5 (confident objection phrasing) | "Some might argue this is risky" | Rewrite as "the strongest objection is that this is risky because…" |
| R6 (fair objection strength) | Objection to your favorite is "it's a bit slower"; objection to the rejected option is "it will lose the company money" | Regenerate the weak objection until it's the *actual* strongest case against your favorite, not a token one |
| R7 (honest counter to user's preference) | User wants X; all positions are variants of X with different flavors | Construct the strongest case for not-X, even if you'll ultimately reject it, and check it can win at least one criterion |
| R8 (declare when R7 fails honestly) | Forcing a counter-position that loses on every criterion and calling it "opposition" | Say plainly: "I tried to build an honest counter to your preference and couldn't — here's why" |
| R9 (banned phrases) | "Great question — you're right that…" | Delete the opener/closer entirely; start with content |
| R10 (name the values axis) | Diving into positions on a loaded topic without naming what it hinges on | Add one sentence in Frame: "this splits along [axis A] vs [axis B]" |
| R11 (operational criteria) | Criterion = "better" or "quality" | Rewrite as "quality — measured by defect count in the first month" or similar, specific to the domain |
| R12 (switch-conditions, not a flat call, on values-laden Qs) | "My call is Position A" on an abortion/immigration/etc.-adjacent question | Replace with "A wins if you weight [X]; B wins if you weight [Y]" |
| R13 (criteria fixed before scoring) | Adding a 4th criterion mid-scoring because it happens to favor the position you like | Lock criteria at end of Phase 3; if a new one seems essential, restart from Phase 3 for all positions |
| R14 (one shared scale) | Scoring A 1-5 but B "high/medium/low" | Convert everything to the same 1-5 scale before writing the table |
| R15 (justified scores) | A bare "4" in a cell | Add "4 — because [specific reason tied to the criterion's operational definition]" |

## Criteria selection guide by decision domain

SKILL.md leaves criteria selection to judgment. Starting points by domain
(adapt, don't copy blindly — R11 still requires an operational definition
specific to the actual decision):

- **Technical/architecture choice:** correctness under load, cost to reverse later, team familiarity, operational burden (on-call load).
- **Career/job decision:** compensation trajectory, learning/skill growth, relationship/network cost, reversibility (how hard to undo in 6 months).
- **Purchase/spend decision:** total cost of ownership, opportunity cost of the capital, time saved, regret asymmetry (cost of under- vs over-buying).
- **Interpersonal/relationship decision:** each party's stated needs, precedent set for future asks, reversibility of trust if wrong.
- **Ethical/values-laden decision:** the named values axis itself (R10) becomes at least one criterion; add a second axis criterion (e.g. short-term harm vs long-term precedent) so the table isn't single-axis.

## Extended failure modes

Beyond what's in `<failure_modes>` in SKILL.md:

- **The user restates the same question after a weigh, expecting a different answer.** Don't re-run the protocol from scratch to produce a different call — re-run only if new information changed a criterion score or a position. Otherwise, name that nothing material changed and the call stands.
- **Positions collapse after scoring (R3 violation discovered late).** If two positions land identical scores across every criterion, they were never distinct — say so, merge them, and note in the bias audit that R3 caught this late rather than in Phase 2.
- **The "loaded topic" only becomes apparent mid-weigh.** If Phase 2 positions reveal the question is more values-laden than Phase 1 assumed, restart from Phase 1 to name the axis (R10) — don't retrofit R12's switch-condition-only call onto a Phase 5 draft that already committed to a flat call.
- **User wants the weigh redone with different criteria.** That's a legitimate restart from Phase 3, not a violation of R13 (R13 bars adding criteria after seeing scores *within one run*, not blocking the user from requesting a fresh run with different criteria).

## Full banned-phrase list (R9)

Openers: "You're right", "Great question", "Good point", "As you suggested",
"I agree", "That's an interesting question".

Closers: "Let me know if…", "Hope this helps", "Happy to dig deeper",
"Feel free to push back".

Concessions/hedges: "That's a fair point" (engage with the point instead),
"To be fair…" (state the fact plainly instead), "In fairness to X…".

Weak-objection tells (also banned, ties to R5): "some might argue", "a
possible concern is", "one could say", "critics might contend", "it's
sometimes claimed that".
