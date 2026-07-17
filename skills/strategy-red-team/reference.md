# Strategy Red-Team — Reference

Deeper material that would bloat SKILL.md's workflow core. Read this when a
plan doesn't fit the common case cleanly — the steps in SKILL.md assume a
single, clear bet; this file covers the edges.

## Scoring the ranking: impact × likelihood × cheapness

SKILL.md Step 4 says rank by "(impact if wrong) × (likelihood wrong) ×
(cheapness to test)" — here is how to score each factor when it isn't
obvious by inspection. Don't show these numbers in the output (the report
stays qualitative); use them only to break ties in your own head.

| Factor | 1 (low) | 3 (medium) | 5 (high) |
|---|---|---|---|
| **Impact if wrong** | Plan degrades gracefully, one workaround away | Plan needs meaningful rework | Plan is dead — the whole bet was this claim |
| **Likelihood wrong** | Plan already cites evidence for it | Plausible but unverified either way | Contradicts something you know, or is a first-time assumption with no precedent |
| **Cheapness to test** | A query, a doc-read, a 5-minute conversation | Requires building a small probe or waiting for a data point | Requires the actual build, or waiting weeks/a full cycle |

Rank by impact × likelihood, then use cheapness as the tiebreaker and as
the reason it's actionable *this week*. A claim that scores high on
impact × likelihood but can only be tested by shipping the whole plan is
still worth listing — but say so plainly in "Cheapest test" ("no cheap
test exists; the plan itself is the test") rather than inventing a fake
cheap proxy.

## Load-bearing vs. cosmetic: a sharper test

Step 1 asks you to separate load-bearing claims from cosmetic ones. Use
this test: **delete the claim from the plan. Does the plan's central
action change?**

- "We'll use Postgres not SQLite" — if the plan's success doesn't hinge on
  which DB, cosmetic. If the plan bets on a specific scaling ceiling only
  Postgres clears, load-bearing.
- "Users will adopt this without training" — almost always load-bearing;
  most execution plans die on adoption, not mechanism.
- "This ships by Friday" — cosmetic unless something else (a launch, a
  budget window, a person's availability) is load-bearing on the date
  itself. Timelines are load-bearing only when a downstream commitment
  depends on them, not by default.

If more than 6–7 claims look load-bearing, the plan is probably bundling
multiple bets. Don't force all of them into one ranked-5 list — name the
bundling in "What I Couldn't Assess" and suggest the user split the plan
or pick which bet to red-team first.

## Failure-mode phrasing: specific vs. generic

The "no generic risk lists" ban (SKILL.md Bans) is the most common way
this skill fails quietly — a line item can *look* specific while still
being generic underneath. Test: could this exact line be pasted into a
red-team of a completely different plan without editing a word? If yes,
it's generic.

| Generic (banned) | Specific (required) |
|---|---|
| "Execution risk" | "Fails if the person who owns the Notion webhook config leaves before the cutover — no one else has touched that integration" |
| "Scope creep" | "Fails if 'weekly digest' quietly grows to include per-project digests before v1 ships — the brief already hints at this in the 'nice to have' section" |
| "Technical debt" | "Fails if the cron→webhook migration is done without also migrating the retry logic, and a silent webhook failure goes unnoticed for a full week" |
| "Adoption risk" | "Fails if the mirror sync is never adopted into daily use because the CLI still requires a manual `sync` invocation nobody remembers to run" |
| "Timeline risk" | "Fails if the Q3 launch date assumes App Store review takes 24h, but the last three submissions from this team took 5–7 days" |

The pattern: name the actual mechanism, person, file, or precedent — not
the risk category.

## Edge cases

**Plan is very short (a paragraph, a Slack message).** Extract what claims
you can; if fewer than 3 load-bearing claims exist, report fewer than 3
(don't pad to hit the range) and say so in "What I Couldn't Assess" —
short input is a legitimate reason for a short kill-list, not a reason to
invent claims.

**Plan already includes a risk section.** Don't just re-rank their list.
Read their stated risks as a starting point, steelman-and-attack each one
on its own merits, and separately hunt for load-bearing claims they didn't
flag as risks at all (often the biggest kills are assumptions the author
didn't think to call out because they seemed obvious to them).

**Plan is a blueprint (code-level, not bet-level).** Route to
`blueprint-review` instead per "Where this sits" — a red-team on
implementation details produces generic engineering risk, exactly the
banned category. If the user insists on running this skill anyway on a
blueprint, look one level up: what bet is the blueprint assuming, and
red-team that instead of the code structure.

**User hasn't chosen a bet yet (comparing options).** Route to `weigh`.
If they run this skill on a document that's actually comparing two
options, say so up front rather than red-teaming one option in isolation
— a red-team of "should we use X" when the real question is "X or Y"
produces a misleading verdict.

**Everything in the plan is well-reasoned.** This is a valid outcome, not
a failure of the skill (see SKILL.md Step 5, "self-refute, don't
fabricate"). Report zero or very few Top Kill-Assumptions, spend more
space in "What's Well-Reasoned," and say plainly that the plan survived
attack. Manufacturing weak kill-assumptions to fill the 3–5 slot is a ban
violation.

**Conflicting evidence in the plan itself.** If the plan cites evidence
both for and against the same claim (common in briefs written over
several revisions), treat it as load-bearing and likelihood-wrong by
default — cite both pieces of evidence in "Evidence to get this week" as
the reconciliation to chase down.

## Relationship to the other adversarial skills

| Skill | Attacks | When plan is at this stage |
|---|---|---|
| `weigh` | Which option to choose | No bet picked yet |
| `strategy-red-team` (this) | Whether the chosen bet survives | Bet picked, not yet built |
| `blueprint-review` | Implementation soundness | Bet survived, blueprint exists |
| `grilling` | Live Socratic pressure-testing, conversational | Any stage, but interactive not a written verdict |

If asked for a ranked, written risk report with kill criteria — this
skill, not `grilling`, even if the request sounds like "stress-test this
plan."
