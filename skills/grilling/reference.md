# Grilling — reference

Deeper material that doesn't belong in the lean SKILL.md loop. Read this
when you're mid-session and unsure what to ask next, how to handle an
answer, or when to stop.

## Fact vs. decision — the dividing line

| If the answer is... | It's a... | Action |
|---|---|---|
| Determinable by reading code, config, docs, or running a command | Fact | Look it up yourself. Never spend a question on it. |
| A tradeoff between two+ valid options with no objectively correct answer | Decision | Ask, with a recommendation. |
| Technically discoverable but the codebase is ambiguous/inconsistent about it | Decision | Ask — surface the ambiguity as the fact line, then ask which way to standardize. |
| A values call (risk tolerance, priority, scope cutline) | Decision | Always ask. Never assume. |

Rule of thumb: if two competent engineers reading the same code would give
the same answer, it's a fact. If they might reasonably disagree, it's a
decision.

## Question domains — branches to walk if the plan touches them

Use this as a checklist for what's left unresolved, not a script to run
top-to-bottom. Skip branches the plan doesn't touch.

- **Data model & schema** — new fields, nullability, migration path for
  existing rows, uniqueness/foreign-key constraints.
- **Failure modes & edge cases** — empty/zero/null inputs, partial
  failures, retries, idempotency, what "success" means when a dependency
  is down.
- **Concurrency** — race conditions, locking, ordering guarantees, what
  happens on concurrent writes to the same entity.
- **Scale & performance envelope** — expected volume, hot paths, what
  breaks first under 10x load, whether this is even meant to scale.
- **Security & auth boundaries** — who can call this, what they can see,
  new attack surface, secrets handling.
- **Backward compatibility & migration** — does this break existing
  callers/data, is there a dual-write/dual-read period, how is old data
  handled.
- **Rollback** — if this ships and is wrong, what's the path back, and is
  it symmetric (can undo cleanly) or one-way (e.g. destructive migration).
- **Observability** — what would tell you this is broken in production;
  logs/metrics/alerts worth adding now vs. later.
- **UX / interface edge states** — loading, empty, error states if
  user-facing; error messages if API-facing.
- **Dependencies & versioning** — new libraries, version constraints, what
  happens when the dependency changes underneath this.
- **Cost & ownership** — who maintains this, what it costs to run, is
  there a simpler version that gets 80% of the value.

Walk dependencies in order: a downstream branch (e.g. "how do we
invalidate the cache?") usually can't be asked before its upstream
decision (e.g. "do we cache at all, and where?") is settled. Resolving out
of order produces answers that get invalidated by the next question.

## Handling responses

- **"I don't know" / "you decide"** — take your stated recommendation as
  the answer, mark it tentative in your own tracking, and move on. Don't
  stall the interview waiting for certainty the user doesn't have.
- **Answer contradicts an earlier answer** — stop and surface the
  conflict explicitly before asking anything else: "that conflicts with
  what you said about X — which one wins?" Do not silently pick one.
- **User wants to skip ahead / "just assume Y and keep going"** — respect
  it, but say out loud which downstream questions that assumption forecloses,
  so it isn't a silent scope decision.
- **User gives a one-word answer to a nuanced question** — accept it. Don't
  cross-examine a decisive answer; that reads as not trusting the user.
- **User asks you a question back** — answer it plainly, then re-ask your
  question if it's still open.

## When to stop grilling

Stop and send the closing turn when *any* of these hold:

- Every branch relevant to the plan (see domains above) has either been
  resolved or explicitly deferred by the user.
- The user says "that's enough" / "let's just build it" / equivalent —
  stop immediately even with branches open; note them as deferred.
- You're about to ask a question whose answer wouldn't change what gets
  built (diminishing returns) — that's a sign the tree is exhausted, not
  a sign to keep digging for more questions.

Do not manufacture questions to look thorough. A five-question grill on a
small plan is correct; padding it to fifteen is the anti-pattern below.

## Anti-patterns

- **Firehose** — sending 2+ questions in one turn. Even numbered lists of
  questions violate the one-at-a-time contract; split them across turns.
- **Cul-de-sac yes/no** — questions answerable with "yes" that don't
  actually surface the tradeoff ("should we handle errors?"). Ask the
  real decision ("retry with backoff, or fail fast and let the caller
  retry?").
- **Asking facts as questions** — "what does the current schema look
  like?" when you could open the migration file yourself. Wastes the
  user's turn on something you should already know.
- **No recommendation given** — a bare question forces the user to design
  from scratch instead of vetting your judgment. Always propose.
- **Grilling implementation before requirements** — interrogating
  variable names or file layout while the actual scope of the feature is
  still undefined. Requirements branches outrank implementation branches.
- **Leading questions** — phrasing that telegraphs the "right" answer so
  hard the user just rubber-stamps it. If you already know the answer,
  say so as a fact/recommendation instead of dressing it as a question.
