# Blueprint Review — Reference

Deeper material for stack detection, fix application, and edge cases.
SKILL.md stays the lean workflow description (read/dispatch/consolidate/
apply); read this file when you need the actual decision rules behind
"which experts", "how do I resolve a conflict", or "what do I do when
the normal case doesn't hold".

## Expert Selection Table

The full routing table for step_2. Include an expert only if the stack
or blueprint content actually touches its domain — dispatching an
irrelevant expert wastes a parallel slot and produces noise findings.

| Expert Agent | Trigger — include if the project/blueprint involves... |
|---|---|
| `laravel-expert-reviewer` | Eloquent, models, validation, config, service container, middleware, Laravel testing |
| `livewire-expert-reviewer` | Livewire components, serialization, wire: directives, lifecycle, events, hydration |
| `alpine-expert-reviewer` | x-data, $dispatch, Alpine directives, client-side state, destroy() |
| `bootstrap-expert-reviewer` | Bootstrap CSS classes, grid, utilities, table styling, Bootstrap components |
| `css-expert-reviewer` | Custom CSS, custom properties, specificity, file organization, cascade |
| `typescript-reviewer` | TypeScript/JavaScript, Node, type safety, async correctness, web/Node security |
| `python-reviewer` | Python, PEP 8, type hints, Pythonic idioms |
| `database-reviewer` | Schema changes, migrations, complex queries, cross-database concerns |
| `security-reviewer` | Auth, user input, secrets, API endpoints, crypto, payments |
| `architect` | System design, scalability, cross-cutting technical decisions (general pass) |
| `code-reviewer` | General code quality, patterns, maintainability (stack-agnostic fallback; also covers Go/Rust/Java/Kotlin/C++ — their dedicated reviewers were pruned 2026-07-14 as untouched stacks) |

**Stack detection signals**, in priority order: (1) frameworks/APIs the
blueprint text names explicitly, (2) file extensions the blueprint's
steps touch, (3) project stack markers — `composer.json` (PHP/Laravel),
`package.json` (JS/TS), `pyproject.toml`/`requirements.txt` (Python),
`go.mod` (Go), `Cargo.toml` (Rust), `pom.xml`/`build.gradle`
(Java/Kotlin), `CMakeLists.txt` (C++). When (1) and (3) disagree (e.g.
blueprint describes a Python script living in a JS monorepo), trust the
blueprint's own content — the experts review what the steps actually
do, not what else lives in the repo.

**Typical pulls, as a sanity check on your own selection:**
- Laravel/web-stack blueprint → 3-5 of the web experts (rarely all 5;
  a backend-only Laravel change skips Alpine/Bootstrap/CSS entirely)
- TypeScript blueprint → `typescript-reviewer` (+ `security-reviewer` if
  it touches auth/input, + `database-reviewer` if it touches
  schema/queries)
- Python backend blueprint → `python-reviewer` (+ `database-reviewer`/
  `security-reviewer` as applicable)

**Project-local agents.** `laravel-expert-reviewer`,
`livewire-expert-reviewer`, `alpine-expert-reviewer`,
`bootstrap-expert-reviewer`, and `css-expert-reviewer` only exist if the
project defines them under its own `.claude/agents/`. Check that
directory before dispatching one. If it isn't defined there, fall back
to `code-reviewer` (plus `security-reviewer`/`architect` as relevant)
for that domain rather than failing the dispatch — a missing
project-local agent is not a reason to skip reviewing that part of the
blueprint.

**Minimum reviewer count.** Always dispatch at least 2. If the
blueprint seems to touch only one domain, pair it with its closest
neighbor: Livewire pairs with Alpine; a lone language reviewer pairs
with `architect` or `security-reviewer`. If nothing stack-specific
clearly fits at all, fall back to `code-reviewer` + `architect`.

## Fix-Application Decision Table

Expanded version of step_6's numbered rules, as a lookup table for the
edge cases that come up once you're actually editing.

| Severity | Default action | Escalation / exception |
|---|---|---|
| CRITICAL | Apply, no exceptions | A blueprint with an unresolved CRITICAL cannot be marked "Ready to execute" — if it truly can't be auto-fixed (e.g. it requires a design decision only the user can make), check "Fix first" and explain why in the Recommendation section |
| HIGH | Apply by default | If applying it would contradict another expert's finding, pick the safer option (see Cross-Expert Conflict Resolution below) and document the trade-off inline in the blueprint step, not just in chat |
| MEDIUM, surgical | Apply directly | "Surgical" = single-line change or word swap (`--bs-danger` → `--color-danger`, `{!! !!}` → `{{ }}`). If you're touching more than one line to satisfy it, it's not surgical — downgrade to a Review note |
| MEDIUM, structural | Add `**Review note (M#):** [...]` to the affected step | Never restructure a step or add new content for a MEDIUM — that's what CRITICAL/HIGH are for |
| LOW | Report only, never auto-fix | Surfaces in the expert's own report; doesn't get a row in the Summary table or an edit — leave for the implementer to judge |

**Never change the blueprint's architecture** while applying fixes —
edits touch task instructions, code templates/snippets, and
verification commands inside existing steps. They do not add, remove,
or reorder steps, change the dependency graph, or alter design
decisions (D1-D6) unless a CRITICAL finding actively proves a design
decision wrong. If a CRITICAL finding does require an architecture
change, that's itself worth flagging as "Redesign needed" rather than
silently restructuring — the user should see that a review changed the
plan's shape, not just its details.

**Re-review of an already-reviewed blueprint.** If the file already
carries a `_Reviewed by /blueprint-review on ...` footnote from a prior
run, replace it in place — don't append a second footnote line. If a
prior run left a full per-finding table or multi-paragraph "Review
Applied" section instead of the one-line footnote (i.e. it predates
this convention, or a manual edit added one), collapse it to the
one-liner as part of this run's fix application.

## Cross-Expert Conflict Resolution

When two experts' recommendations for the same step/line contradict
each other, don't silently pick one — surface it in "Cross-Expert
Conflicts" and use these heuristics to choose the applied fix:

- **Security vs. anything else** — security wins. A performance or
  ergonomics suggestion that reopens a security finding is rejected;
  document why in the blueprint.
- **Framework-idiom vs. hand-rolled** — prefer the framework's own
  convention (e.g. Bootstrap utility class over hand-written CSS
  targeting the same property) unless the other expert's finding is
  CRITICAL/HIGH and the idiomatic route can't satisfy it.
- **Two style/idiom experts disagree on the same line** (e.g. CSS
  expert wants a custom property, Bootstrap expert wants a utility
  class covering the same rule) — prefer whichever expert's domain owns
  the file/selector in question; if genuinely ambiguous, apply neither
  automatically and leave a Review note asking the implementer to pick.
- **Architecture pass vs. a domain expert** — if your own step_4
  architecture finding conflicts with a domain expert's fix (e.g. you
  flagged a step-ordering issue that the expert's suggested fix would
  worsen), the architecture finding wins for structure, the expert's
  finding wins for implementation detail within the (now-reordered)
  step.

## Failure Modes & Edge Cases

| Situation | Handling |
|---|---|
| Blueprint path doesn't exist / wasn't provided | Ask the user for the path — don't guess a filename |
| No expert clearly fits any domain | Fall back to `code-reviewer` + `architect` (see Minimum reviewer count above) |
| An expert agent fails to return / times out | Don't block the others — note the domain as "review incomplete (agent did not return)" in the Experts Dispatched list, and factor that into the Recommendation (a domain with no coverage is not the same as a domain with a clean report) |
| All experts return "No Issues Found" | Still produce the full report — an all-clean pass is real signal, not a reason to skip the report. Recommendation = "Ready to execute" |
| Blueprint has no explicit numbered steps (unstructured plan) | The architecture review (step_4) still runs against whatever structure exists; findings reference the nearest heading/section instead of "Step N" |
| Batch directory has zero matching `*.md` files | Report "found 0 plan files" and stop — don't dispatch anything |
| Batch directory has more files than the concurrency cap (4) | Launch the first 4, queue the remainder, don't silently drop them |
| Two batch files reference each other (e.g. one plan's step depends on another plan's output) | Note the cross-reference in each agent's dispatch prompt so both reviews account for it — don't review them as fully independent |
| Partial batch failure (one file's agent fails) | Don't block the rest — report the failure in the Batch Summary's Status column as "Failed" and let the user decide whether to retry that file alone |
| Fix would touch a line already carrying a prior run's `Review note (M#)` | Resolve the note (apply or supersede it) rather than stacking a second note on the same line |

## Batch Mode: Concurrency & Agent Prompt

The full per-file agent prompt (also in SKILL.md's `<batch_mode>`
section — duplicated here only because this file is the one you'll
have open when actually composing a batch dispatch):

```
You are running blueprint-review on a single plan file.

Read the plan at [PATH]. Then:
1. Detect the project's stack and identify which domain experts are relevant
   (see the expert-selection table in reference.md)
2. Dispatch those expert reviewer agents in parallel
3. Perform architecture review yourself while experts run
4. Consolidate findings, rank by severity
5. Apply all CRITICAL and HIGH fixes directly to the plan file
6. Append a one-line "Reviewed by" footnote to the plan (full report stays in chat)

Use the Agent tool for expert dispatch. Always include at least 2 reviewers
(fall back to code-reviewer + architect if no stack-specific expert fits).
Report your summary when done.
```

Cap concurrent agents at 4. This isn't arbitrary — it's the same
ceiling the skill uses for parallel expert dispatch within a single
file, kept consistent so a batch run's total concurrency (files ×
experts) stays bounded even on large directories.
