# Brainstorming — reference

Deeper material that would clutter SKILL.md's workflow core. Read this when
you need technique beyond "ask follow-up questions" — reframing moves,
calibrating pushback, deciding when to break conversational flow for
structured input, and the file conventions this skill's outputs follow.

## Reframing & exploration techniques

Use these to generate angles, not as a checklist to march through out loud.
Reach for one when the conversation stalls or is circling the same framing.

- **Five whys** — when the user states a goal, ask why it matters one level
  up. Often the stated problem is a proxy for a different real one ("we need
  a faster export" → why → "reports feel stale" → why → the actual gap is
  freshness, not speed).
- **Inversion** — "what would make this fail completely?" surfaces
  constraints and risks the forward framing skips past.
- **First principles** — strip a proposed solution back to the constraints
  it's actually satisfying, then ask if a differently-shaped solution
  satisfies the same constraints more cheaply.
- **Pre-mortem** — "imagine we shipped this and it was a mistake — what's the
  postmortem say?" Good for decisions the user seems too attached to.
- **SCAMPER** (Substitute / Combine / Adapt / Modify / Put to another use /
  Eliminate / Reverse) — useful when iterating on an existing thing rather
  than exploring from a blank page.
- **"Yes, and" vs "yes, but"** — when building on an idea, "and" extends it;
  when stress-testing it, name the "but" plainly rather than burying it in a
  hedge. Don't dress up disagreement as agreement.

## Calibrating pushback

Honest pushback is more valuable than agreeableness (see SKILL.md), but
pushback that lands as obstruction burns trust and stalls the session. Rough
calibration:

| Signal | Response |
|---|---|
| User is exploring, hasn't committed | Push back freely — this is the cheapest moment to find the flaw |
| User has stated a decision and is moving to specifics | One clear objection if it's load-bearing; don't relitigate a closed decision repeatedly |
| User says "I know, but I want to do it anyway" | Register it once, then follow their lead — it's their call, not a debate to win |
| Idea is weak on a minor axis, strong on the main one | Skip it — not every flaw needs airing, only the ones that matter to the goal |
| User is stuck / hasn't proposed anything yet | Reframe (see techniques above) rather than critique — there's nothing to push back on yet |

## When to use AskUserQuestion vs stay conversational

Default is conversational — most brainstorming should feel like talking, not
filling out a form. Reach for `AskUserQuestion` only when:

- The conversation has surfaced a small, concrete set of directions (2-4) and
  further conversational back-and-forth is just restating them
- The user explicitly seems stuck choosing, not stuck thinking
- A single answer meaningfully changes what gets explored next (branching
  point, not a detail)

Don't use it for: open-ended "what do you think" moments, anything with more
than ~4 reasonable options (that's a sign the options aren't crisp yet — keep
talking), or early in a session before the problem space is explored.

## File conventions

**`~/.claude/brainstorming/notes.md`** — append-only session log, oldest
entries at the bottom (newest at top). One block per session using the
format in SKILL.md's `<notes_and_memory>`. Keep "Key ideas" as terse bullets,
not prose paragraphs — this file gets skimmed at the start of future sessions,
not read end-to-end.

**`~/.claude/brainstorming/idea-<name>.md`** — standalone file for a single
idea worth developing outside the session log, when it would get buried in
notes.md otherwise. No fixed structure — it's exploratory writing, not a
template. Name it for the idea, not the date.

**`~/.claude/brainstorming/handoff-<slug>.md`** — see `template.md` for the
structure. Always kebab-case slug naming the topic (not the date — dates live
inside the file's content trail via notes.md, not the filename).

## Handoff quality bar

The handoff prompt is the one artifact from this skill that another skill
(`full-pipeline`) consumes unattended — it's worth getting right. In
practice, real handoffs sometimes deviate from the canonical 6-section
template when the destination isn't `full-pipeline` (e.g. a handoff aimed at
`status-update` legitimately swaps in "Audience" / "Sources to read" /
"Style rules" sections instead). That's fine — the template is the default
shape, not a rigid contract. What's not fine, regardless of destination:

- **Inventing acceptance criteria** the conversation never discussed, to make
  the section look complete
- **Forcing convergence** — writing "Key Decisions Made" for a conversation
  that was genuinely exploratory and didn't land anywhere. Say so instead.
- **Backfilling scope** — treating anything unmentioned as "out of scope"
  rather than only what was explicitly excluded
- **Losing the conversational tone in the wrong place** — the handoff itself
  should be terse and structured (unlike the conversation that produced it),
  but don't let structure become padding: every bullet should trace back to
  something actually said
- **Skipping Open Questions to look finished** — an honest unresolved list is
  more useful to the pipeline than a falsely tidy one

## Session opening patterns

The `<quick_start>` step ("ask what they're thinking about") is deliberately
open — resist the urge to add structure to it. If notes.md surfaces a
relevant past thread, mention it as a single aside, not a recap ("last time
we looked at this we ruled out X — still true?"), then let the user set the
direction.
