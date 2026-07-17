# grill-with-docs — reference

Deeper rules for the ADR/glossary side of the skill. SKILL.md stays the lean
workflow; this is what to check when a situation isn't covered by the three
bullets there. Not needed for a routine interview where every answer maps
cleanly to one new decision — read it when something in the table below
actually comes up.

## Is this decision worth an ADR?

Not every settled answer needs a file. Judge by whether a future reader,
missing this context, would make a different (worse) choice.

| Signal | ADR it | Skip it |
|---|---|---|
| Reverses or forecloses an alternative someone could reasonably pick later | yes | — |
| Sets a convention other decisions will build on (naming, storage shape, protocol) | yes | — |
| Answers "why not the obvious thing" | yes | — |
| Pure implementation detail with one sane option | — | yes, fold into context of a nearby ADR if relevant |
| Restates something already decided (interview revisits it, answer unchanged) | — | yes, no new ADR |
| Scoping/logistics ("we'll do auth in a follow-up") not a design decision | — | yes, could be a TODO instead |

When in doubt, write it — a thin ADR costs little; a missing one costs a
repeated argument in six months.

## Numbering and file naming

- `docs/adr/NNNN-short-kebab-title.md`, `NNNN` zero-padded to 4 digits.
- Numbers are sequential across the *whole* directory and never reused —
  a superseded or deprecated ADR keeps its number forever. Determine the
  next number by listing existing files, not by counting non-deprecated
  ones.
- Slug the title yourself (lowercase, hyphens, no stopwords needed) — keep
  it short enough to skim in a directory listing.
- Create `docs/adr/` on the first decision that warrants one, not
  preemptively at interview start. Same for `docs/glossary.md` on the first
  new term.

## Status lifecycle

```
Proposed ──(interview confirms)──> Accepted ──(later decision reverses it)──> Superseded by ADR-NNNN
                                        │
                                        └──(abandoned, no replacement)──> Deprecated
```

- **Proposed**: settled provisionally but the interview isn't done, or the
  user flagged it as tentative ("let's go with that for now"). Don't mark
  Accepted just because an answer was given — mark it when the user treats
  it as final.
- **Accepted**: the normal end state for a decision that survived the grill.
- **Superseded by ADR-NNNN**: when a later answer in the *same* interview
  (or a later grill-with-docs session) reverses an earlier one, do NOT edit
  the old ADR's Decision/Consequences in place — that erases the "why we
  changed our minds" trail. Instead: write a new ADR, set the old one's
  Status line to `Superseded by ADR-000X`, and have the new ADR's Context
  mention what it supersedes and why.
- **Deprecated**: the decision no longer applies and nothing replaced it
  (feature cut, direction abandoned). Leave Context/Decision/Consequences
  untouched as a historical record; only the Status line changes.

## Glossary conventions

- One shared `docs/glossary.md`, not one file per term. Entries are `###`
  headings in alphabetical order — insert each new term in place, don't
  append to the bottom and re-sort later (it never happens).
- A term gets **redefined**, not accreted: if the interview refines an
  earlier definition, replace the body text under that heading. Do not
  keep the old wording as a second paragraph "for history" — that's what
  the ADR that touched it is for (cross-reference it instead of duplicating
  the old text).
- If two ADRs use the same domain word differently, that's a sign the
  glossary entry is ambiguous — resolve it in the glossary (one definition)
  and note the tension in whichever ADR is the odd one out, rather than
  letting both ADRs silently disagree.
- Glossary entries don't need their own ADR-style Status — they're living
  reference text, not decisions.

## Edge cases

| Situation | Handling |
|---|---|
| One answer settles two decisions at once | Split into two ADRs. A reader searching "why did we pick X" shouldn't have to also read an unrelated Y. |
| A decision only rephrases an existing ADR | Don't write a new one — if it adds nuance, fold that nuance into the existing ADR's Consequences and bump nothing (no new number). |
| Interview ends with a decision still open | File it as `Proposed`, and say so out loud in the wrap-up — don't silently mark it Accepted to make the docs look complete. |
| ADR's Decision text needs a term not yet in the glossary | Add the glossary entry first (or in the same pass), then reference it from the ADR — never introduce a load-bearing term only inside an ADR. |
| User backtracks mid-interview on something already written up | Supersede, don't rewrite (see Status lifecycle above). |
| Two candidate ADR numbers look free (gap from a deleted draft) | Never reuse a gap — always take max(existing) + 1. Gaps are fine; they're not filled in later. |
| Project has no `docs/` directory at all | Create `docs/adr/` (and `docs/glossary.md` on first term) at the project root — don't ask where, don't nest under `src/`. |

## Interaction with the grilling flow

The `/grilling` interview drives one question at a time; the docs side is
strictly a side effect of *settled* answers, never a reason to slow the
interview down:

- Don't pause the interview to "go write the ADR" as a visible step —
  write it, then continue to the next question. The user is here for the
  grill, not a docs review.
- Don't ask the user to approve ADR wording separately from approving the
  decision itself — if they confirmed the decision, the ADR is just that
  confirmation in file form.
- If an answer is still being negotiated (recommendation given, user
  pushing back, not yet settled) — don't write anything yet. Only a
  reached shared understanding produces a file.
