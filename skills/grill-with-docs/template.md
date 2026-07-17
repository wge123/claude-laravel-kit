<!--
TEMPLATE — grill-with-docs output artifacts
This skill produces TWO paired file types per interview: one ADR per settled
decision, and shared entries in one project-wide glossary. Copy the relevant
part below each time a decision or a new term is settled. Delete this comment
block before committing either file for real.

See reference.md for numbering rules, status lifecycle, and edge cases
(revised decisions, duplicate terms, multi-decision answers).
See examples/sample.md for both parts filled in from a real interview turn.
-->

<!-- ============================================================ -->
<!-- PART 1 — one ADR per settled decision                        -->
<!-- File: docs/adr/NNNN-short-kebab-title.md                     -->
<!-- NNNN = next sequential number, zero-padded to 4 digits,      -->
<!-- never reused even if this ADR is later superseded/deprecated -->
<!-- ============================================================ -->

# ADR NNNN: <Decision title — the choice made, not the topic>

<!--
Status: pick one.
  Proposed              — settled in the interview but not yet confirmed
                           as final (e.g. interview still in progress)
  Accepted              — the interview reached shared understanding on it
  Superseded by ADR-NNNN — a later decision reversed this one; cross-link both ways
  Deprecated             — abandoned with no replacement decision
-->
- Status: Proposed
- Date: YYYY-MM-DD

## Context

<!--
Why this decision needed making — the constraint, tension, or open question
the interview surfaced. 2-4 sentences. Name any glossary term this context
depends on (`term`) rather than redefining it here.
-->

## Decision

<!--
The actual choice, stated as a decision, not a description of options.
"We will X" not "X seems reasonable." If the interview surfaced a
recommended answer that was NOT taken, note the recommendation and why it
was overruled — that's useful context for the next reader.
-->

## Consequences

<!--
What this commits us to, what it rules out, what it makes harder later.
Include both the upside and the cost — an ADR with only upside wasn't
stress-tested. If this decision depends on or blocks another ADR, link it.
-->

<!-- ============================================================ -->
<!-- PART 2 — one entry per new/changed domain term                -->
<!-- File: docs/glossary.md (single shared file, append/update)    -->
<!-- Entries stay in alphabetical order by heading                 -->
<!-- ============================================================ -->

### <Term>

<!--
The definition as agreed during the interview — one to three sentences,
precise enough that two different people would build the same thing from
it. If this redefines an earlier entry, keep one definition (the current
one) and don't leave the old wording in place — the glossary is meant to
be looked up, not diffed.
-->

<!-- Optional: cross-reference the ADR that established or last touched
     this term, e.g. "See ADR 0003." Omit if the term isn't ADR-specific. -->
