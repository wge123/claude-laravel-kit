# Worked example — reviewing and fixing a skill draft

A realistic use of this skill: someone hands you a draft `SKILL.md`, and you apply the
vocabulary to find what's wrong and fix it. This is the shape that review should take.

## Input — draft `changelog-entry/SKILL.md`

```markdown
---
name: changelog-entry
description: A tool for helping write changelog entries.
---

## Overview

This skill helps you write a good changelog entry for a pull request.

## Steps

1. Read the diff.
2. Don't write vague entries like "fixes bugs" or "misc changes" — never be vague.
   Don't forget to mention breaking changes. Don't skip the version bump.
3. Write the entry. Make sure it's good and complete and covers everything that
   changed, and also make sure you're being thorough about checking all the files,
   and be comprehensive, and don't miss anything, and be careful not to leave
   anything out.
4. Add it to CHANGELOG.md.
5. Also, remember: changelog entries should be written in the imperative mood,
   changelog entries should be one line each, and changelog entries should not
   include internal ticket numbers.
```

## Review notes

- **No leading word in the description**, and it duplicates the body's job instead of
  listing branches — "A tool for helping write changelog entries" tells the agent
  nothing a title doesn't already say. Rewrite as trigger phrasing: *when* does this
  fire?
- **"## Overview" heading is a no-op** — the opening line already does this job; the
  heading and the sentence under it say the same thing the frontmatter's `description`
  should already carry into the body.
- **Step 2 is negation stacked four deep** ("Don't… never… Don't… Don't…") with no
  positive target on three of the four. This primes the exact vagueness it's trying to
  ban — the elephant is now the most available concept in the step. Rewrite each as the
  positive behavior.
- **Step 3 is a wall of near-synonyms for "be thorough"** — "good and complete," "covers
  everything," "thorough about checking all the files," "comprehensive," "don't miss
  anything," "don't leave anything out" is the same instruction restated six times. Six
  repetitions of a weak modifier is still a no-op six times over; one sharp, checkable
  completion criterion replaces all of it.
- **Step 5's three rules are reference, not a step** — they don't describe an action in
  sequence, they're facts to check against. Filed under "Steps" they read as something
  to do *after* step 4, when they actually constrain steps 2–4. Co-location fix: move
  them beside the step they govern, or make them their own reference heading.
- **Duplication risk**: "breaking changes" gets mentioned once in step 2 as a
  don't-forget; if a later section also lists formatting rules for breaking changes,
  that's the same meaning in two places. (Not present here, but the kind of thing this
  pass should check for — see [`reference.md`](../reference.md#failure-mode-audit-checklist).)

## Fixed output

```markdown
---
name: changelog-entry
description: Write a changelog entry for a pull request — use when a PR is ready to merge and needs a CHANGELOG.md line, or the user asks to "write the changelog entry."
---

Writes one CHANGELOG.md line for the current PR: specific, imperative, and checked
against the diff rather than the PR title.

1. Read the full diff — not just the PR description. Done when: every changed file is
   accounted for, including config and migrations.
2. Draft the entry against the diff. Name the specific behavior that changed ("cap
   retry backoff at 30s"), not the category of change ("fixes bugs"). If the diff
   includes a breaking change or a version bump, say so explicitly in the entry.
3. Add the entry to CHANGELOG.md.

## Format rules

- Imperative mood ("Add", not "Added")
- One line per entry
- No internal ticket numbers
```

Net effect: 20 lines → 15, three real steps instead of one step doing five jobs, zero
bare negations, one completion criterion instead of six restatements of "be thorough."
