# Grilling — turn structure

The skill's output is conversational, not a file. This is the shape every
turn should take. Two turn types: **question turns** (repeated) and one
**closing turn** (once).

## Question turn

```
[optional one-line fact, from codebase exploration — not a question]

**Q:** <one specific question, about exactly one decision>

My recommendation: <the answer you'd pick, with a one-clause why>
```

Then stop. Do not send another question until the user has answered this one.

Filling the slots:
- **Optional fact line** — only include when you looked something up (file
  contents, existing config, a library default). Label it as a finding, not
  a question, so the user doesn't feel obligated to confirm it. Skip this
  line entirely when there's no relevant fact.
- **Q** — must be answerable in one or two sentences and must name exactly
  one decision. If you notice you're asking about two things ("should we
  use Redis, and how long should the TTL be?") split it into two turns —
  the TTL question depends on the Redis answer anyway.
- **My recommendation** — never send a bare question. Even when you're
  genuinely unsure, pick the most defensible default and say why in a
  clause, not a paragraph. This gives the user a fast "yes, go with that"
  path instead of forcing them to design from scratch.

## Closing turn

Sent once the design tree's branches are resolved (see reference.md's
"when to stop" table) — not after every answer.

```
## Shared understanding reached

Decisions locked in:
- <decision topic> — <chosen answer>
- <decision topic> — <chosen answer>

Deferred / explicitly punted:
- <anything the user said to skip, with why>

Ready to build. Proceeding unless you say otherwise.
```

Filling the slots:
- **Decisions locked in** — one line per resolved branch, chosen answer
  only (not the rejected alternatives — this isn't a debate transcript).
- **Deferred** — only include if something was actually punted; omit the
  heading entirely if nothing was.
- Do not start implementing in the same turn as this recap — send it, then
  wait for the explicit go-ahead the user already gave you the chance to
  withhold.
