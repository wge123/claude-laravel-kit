# Template — a new SKILL.md

The artifact this skill exists to help you produce: a well-formed `SKILL.md`. Copy the
block below into `<skill-name>/SKILL.md` and fill every `<slot>`. HTML comments explain
the decision behind each slot — delete every comment once the slot is filled; they are
authoring aids, not skill content.

```markdown
---
name: <kebab-case, MUST exactly match the containing directory name>
description: <one sentence — leading word first, one clause per branch, no synonym-duplicated triggers>
<!-- Delete the description line entirely (not just blank it) and add the line below instead
     if this skill should be user-invoked only: -->
disable-model-invocation: true
---

<!-- OPENING LINE: one sentence, no "## Overview" heading — the first line IS the overview.
     State what the skill does and, if not obvious, why (what problem it wrangles). -->
<opening line>

<!-- Only if this skill coins vocabulary the agent needs repeatedly: bold each term on first
     use and say where it's defined (inline heading below, or a disclosed reference.md /
     GLOSSARY.md). Delete this paragraph if the skill introduces no new terms. -->

## <first heading>
<!--
  DECISION — does this skill have STEPS, flat REFERENCE, or both?
   - STEPS: ordered actions the agent performs in sequence. Use when order matters.
     Every step ends on a completion criterion — write it explicitly, and make it:
       * checkable   — the agent can tell done from not-done without guessing
       * exhaustive, where it matters — "every X accounted for", not "produce a list"
     A vague criterion invites premature completion (the agent moves on before the
     step is genuinely finished).
   - REFERENCE: rules, definitions, facts consulted on demand, no inherent order.
     A flat peer-set of headings/bullets is a fine shape for this — not a smell.
   - BOTH: put steps first (the primary tier), reference below it.
-->
1. <action a fresh agent can execute without asking a follow-up question> — done when: <completion criterion>
2. <...>

## <reference heading — rules / conventions / decision table / failure modes / etc.>
<!-- Co-locate: a concept's definition, rules, and caveats live under ONE heading, not
     scattered across several. If two headings would say the same thing, that's
     duplication — collapse them, don't cross-reference. -->
- <fact or rule, stated once>

<!-- Only add this section if the skill folder has files beyond SKILL.md. One row per
     file; the sentence is a context pointer — WHEN to open it, not what it contains
     (the agent can read the file to learn what's in it; it can't infer when to bother). -->
## Bundled resources
- `reference.md` — <trigger condition for opening it>
- `examples/sample.md` — <trigger condition, usually "before producing output the first time" or "when unsure what 'done' looks like">
- `scripts/validate.sh <artifact>` — <what it checks, when to run it — usually "after drafting, before calling the work finished">
```

## Pre-ship checklist

Run this against the filled template before treating the skill as done. Delete it from
the real file — it is a check you run once, not content the agent reads every invocation.

- [ ] `name` in frontmatter matches the directory name exactly
- [ ] invocation choice is deliberate: description kept (model-invoked) *or*
      `disable-model-invocation: true` set (user-invoked) — not an accidental default
- [ ] description (if kept) front-loads the leading word and has one clause per genuinely
      distinct branch — no branch spelled out twice under different words
- [ ] every step ends on a completion criterion that is checkable, and exhaustive where
      exhaustiveness matters
- [ ] reference only some branches need is disclosed behind a pointer file, not inlined
      for every run to pay for
- [ ] every sentence survives the no-op test — cut it and does behavior actually change?
- [ ] no bare prohibition ("don't…", "never…") without the positive target stated next to it
- [ ] no meaning duplicated across two headings, two files, or a heading and its own bullet
- [ ] the whole file still reads in one sitting — if not, push more down the hierarchy or
      split by branch/sequence
