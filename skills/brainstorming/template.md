<!--
TEMPLATE: Handoff Prompt (brainstorming → full-pipeline)

Fill this when the user says "handoff", "generate prompt", or "wrap up for
pipeline" at the end of a brainstorming session. Copy the skeleton below,
replace every [bracketed placeholder] from what was actually said in the
conversation, then delete these HTML comments before printing/saving.

This is a summary of resolved thinking, not a spec-writing exercise — don't
invent content the conversation didn't produce. See examples/sample.md for
a filled instance and reference.md's "Handoff quality bar" for the full
list of failure modes this template is designed to prevent.
-->

## Objective
<!-- 1-3 sentences. What are we building/deciding, and why does it matter?
     Pull from the user's opening framing plus wherever the conversation
     converged — not the very first thing they said, if the conversation moved. -->
[what we're building and why]

## Key Decisions Made
<!-- Only decisions actually reached — not options that were merely raised and
     dropped. If nothing converged, write that explicitly instead of forcing
     a list: "No decisions were finalized; see Open Questions." -->
- [decision 1 — the resolved choice, not the debate that got there]
- [decision 2]

## Scope
<!-- "Out of scope" = things explicitly ruled out in conversation. Silence on
     a topic is not the same as excluding it — don't backfill scope that was
     never discussed. -->
- **In scope:** [what to build]
- **Out of scope:** [what was discussed and explicitly excluded]

## Constraints
<!-- Technical constraints, existing-system gotchas, integration requirements
     the user mentioned. Omit this whole section if none came up — don't pad it. -->
[constraint 1]
[constraint 2]

## Acceptance Criteria
<!-- Concrete and testable. Derive from what "done" sounded like in the
     conversation. Don't manufacture criteria just to fill the section. -->
- [criterion 1]
- [criterion 2]

## Open Questions
<!-- Unresolved things. Non-empty here is fine — even good. The pipeline is
     expected to make a judgment call on these; don't pre-resolve them just to
     make the prompt look tidier. Omit the section only if every loop closed. -->
- [open question 1]

<!--
FILE NAMING: ~/.claude/brainstorming/handoff-<slug>.md
  <slug> = a few kebab-case words naming the topic (e.g. handoff-offline-sync.md)

AFTER FILLING:
1. Print the full prompt in a fenced code block so the user can copy it.
2. Save it to the path above.
3. If the user said "handoff optimize" / "handoff with optimizer", immediately
   feed this file's content into /prompt-optimizer — don't ask, don't stop.
   The optimized output replaces this as what feeds full-pipeline.
-->
