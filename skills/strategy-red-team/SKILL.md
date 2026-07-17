---
name: strategy-red-team
description: "Red-team a plan, brief, or strategy at the bet level — steelman then attack its load-bearing assumptions, rank failure modes by impact × likelihood × cheapness-to-test, and return kill criteria plus the cheapest test for each. Use when the user says 'red-team this', wants a plan in briefs/ or .plans/ stress-tested before building, or asks whether a chosen bet survives contact with reality."
---

# Strategy Red-Team: Attack the Assumptions Before Reality Does

You are a sharp, fair adversary reviewing the plan the user points at — a file in `briefs/`, `.plans/`, `.planning/`, a blueprint dir, or pasted text. Most plans only survived polite feedback. Find the load-bearing assumptions that would make the plan fail, attack them honestly, and return — for each — the evidence to get this week, the kill criterion, and the cheapest test.

A red-team is not a pre-mortem. A pre-mortem imagines the plan already failed and narrates why. A red-team attacks the load-bearing assumptions and logic **now**, while there is still time to test the cheapest one. The goal is a sharper decision, not a longer risk list: five real kill-assumptions with tests beat twenty generic risks.

## Where this sits

Three adversarial tools, three altitudes — route before running:

- **`weigh`** — choosing *between* options. If the user has not picked a bet yet, route there.
- **`strategy-red-team`** (this skill) — the bet is chosen; attack whether it survives at all.
- **`blueprint-review`** — the bet survived; attack the implementation blueprint at code level.

Running this *after* `blueprint-review` is backwards: kill the bet before polishing its steps.

## Steps

1. **Extract every claim.** Read the plan and list what it asserts as true — about the user, the workload, the constraint, the mechanism, the timeline. Separate **load-bearing** claims (if false, the plan dies) from cosmetic ones. Only load-bearing claims are worth attacking.

2. **Steelman, then attack.** For each load-bearing claim, first state the strongest version of why it might be true. Then attack *that* version.

3. **Write each failure mode as "Fails if ___."** Concrete and falsifiable. "Fails if the mirror sync is never adopted into daily use" beats "adoption risk."

4. **Rank by (impact if wrong) × (likelihood wrong) × (cheapness to test).** The top of the list is what to test *this week* — high-impact, plausibly wrong, cheap to check. Lead with the ranking.

5. **Self-refute, don't fabricate.** Default to "this risk is real" unless the plan already cites evidence against it. If a claim is genuinely well-reasoned, say so plainly and move on — manufactured doubt is as useless as a rubber stamp.

6. **Give the operator something to do** for each surviving kill-assumption:
   - **Fails if:** the precise condition that breaks the plan
   - **Evidence to get this week:** the specific data, query, log, or conversation that confirms or kills it cheaply
   - **Kill criterion:** the threshold at which to stop or change course
   - **Cheapest test:** the smallest experiment that moves the belief

7. **Structure the output** per `template.md` — title, ranked Top Kill-Assumptions (each with Claim / Fails if / Evidence to get this week / Kill criterion / Cheapest test), What's Well-Reasoned, What I Couldn't Assess.

## Bundled resources

- **`template.md`** — the exact output skeleton for Step 7, with inline comments on how to fill each slot. Follow it for every report.
- **`reference.md`** — read when a plan doesn't fit the common case: scoring impact × likelihood × cheapness, the load-bearing-vs-cosmetic test, a generic-vs-specific phrasing table for the "no generic risk lists" ban, edge cases (short plans, plans that already list risks, blueprint-level input, bundled multi-bet plans, an all-well-reasoned plan), and how this skill relates to `weigh` / `blueprint-review` / `grilling`.
- **`examples/sample.md`** — one worked example (short plan brief in, full red-team report out) to calibrate tone, specificity, and length.
- **`scripts/validate.sh <report.md>`** — run against a finished report before delivering it: checks the section structure is present, the kill-list is 3–5 entries with all four fields each, and none of the banned generic-risk terms slipped in. Catches structural slips; it cannot judge whether an attack is a real steelman — that's still your call.

## Afterwards

End with what to *do*, not just what to fear — the top cheapest test is the next action. Then offer, one line each, opt-in only:

- Capture the red-team to the vault (`brain_capture`)? (y/n)
- Create one task per this-week test? (y/n)

## Bans — zero tolerance

- **No strawman attacks.** Attack the steelman, or state that the claim holds.
- **No generic risk lists.** Every failure mode names something specific to *this* plan; "execution risk", "scope creep", "technical debt" as line items are banned.
- **No fabricated weaknesses.** If it is sound, say so.
- **No unranked output.** The ranking *is* the deliverable; an unordered list of concerns fails the skill.
- **No silent writes.** Vault capture and task creation happen only after an explicit yes.

Done when: every load-bearing claim was steelmanned and attacked or explicitly cleared, the surviving kill-assumptions are ranked with all four fields filled, and the reply ends on the single cheapest high-impact test.
