<!--
TEMPLATE — Red-Team Report

Fill-in skeleton for the skill's output artifact (see SKILL.md Step 7).
Copy the structure below verbatim; replace every [bracketed] slot.
Delete this comment block before delivering the report — it is authoring
guidance only, not part of the artifact.

Sizing: 3–5 Top Kill-Assumptions, never more. If more than 5 load-bearing
claims survive Step 1's extraction, that's a signal the plan bundles
multiple bets — flag that in "What I Couldn't Assess" rather than padding
the ranked list.
-->

## Red-Team: [plan in one line — name the bet, not the whole document]

<!--
One line. Should let a reader who never saw the plan know what decision
is being tested. E.g. "Migrate the daily-plan job from cron to a Notion
webhook trigger" — not "Review of daily-plan.md".
-->

### Top Kill-Assumptions (ranked, 3–5 max)

<!--
Ranked by (impact if wrong) × (likelihood wrong) × (cheapness to test) —
highest product first. The #1 entry is what the reader should test THIS
WEEK. Do not present these in document order or alphabetically; the
ranking is the deliverable.

Repeat this five-line block once per surviving kill-assumption. Every
field is required — an entry missing "Kill criterion" or "Cheapest test"
is not done.
-->

- **Claim:** [the load-bearing assertion, stated as the plan's author would state it — the steelman, not a strawman]
- **Fails if:** [concrete, falsifiable condition — "fails if X happens", not "risk of X"]
- **Evidence to get this week:** [a specific query, log, metric, doc, or conversation — something the reader can go get today, not "more research"]
- **Kill criterion:** [the threshold that means stop or pivot — a number, a date, a yes/no signal]
- **Cheapest test:** [the smallest experiment that moves the belief — cheaper than building the whole plan to find out]

<!-- repeat the 5-line block above for each of the remaining kill-assumptions (2 to 5 total) -->

### What's Well-Reasoned

<!--
What holds up under attack, and why. Required even when short — a
red-team with nothing here reads as a rubber stamp with extra steps, or
as an attack that skipped steelmanning. One or two sentences is enough
if that's genuinely all that survives scrutiny; do not pad.
-->

[claim or mechanism] — [why the attack didn't land]

### What I Couldn't Assess

<!--
Gaps where the plan didn't give enough to judge — missing data, an
assumption stated without support either way, a claim outside your
domain knowledge. Naming these honestly is part of the skill's
no-fabrication ban: don't manufacture a verdict you can't back.
-->

[gap] — [what would be needed to judge it]

---

<!--
Close with action, per SKILL.md "Afterwards" — not part of the
structured report body above, but required in every delivery.
-->

**Next action:** [restate the #1 cheapest test as a concrete next step]

Capture this red-team to the vault? (y/n)
Create one task per this-week test? (y/n)
