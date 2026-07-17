<!--
TEMPLATE — study dossier skeleton for /repo-study.
This is the shape `dossier` (workflow synthesize step) must come back in, and what
Step 4 writes to ~/Developer/Study/.dossiers/<owner>__<repo>.md.
Fill every {{slot}}, delete every HTML comment, delete this header block.
See examples/sample.md for a filled worked example, reference.md for depth on
edge cases (monorepos, small repos, re-studies, missing lenses).
-->
---
repo: {{owner}}/{{repo}}
studied: {{YYYY-MM-DD}}
commit: {{short git rev-parse HEAD of the clone}}
---

# {{Project Name}} — Study Dossier

## What it is (one paragraph)

<!--
One dense paragraph: what problem it solves, what kind of thing it is
(library / CLI / service / framework / plugin), its central mechanism, and
where the "real" runtime logic lives vs. what's glue/config. This is the
paragraph the user reads if they read nothing else — earn it. -->

{{one-paragraph summary}}

## Architecture (end-to-end flow, load-bearing abstractions, with file paths)

<!--
Trace one full request/command/event lifecycle from entry point to output.
Name the load-bearing abstractions (the 3-6 types/classes/modules everything
else depends on) and cite their file paths inline, e.g. `src/router.go`. -->

{{numbered or prose walkthrough of entry point → core flow → output, with paths}}

## Subsystem map

<!--
One subsection per subsystem the fleet read (or per module you read directly
if you took the small-repo escape hatch). 4-8 is typical; fewer for small
repos. Each subsection needs: purpose, a key-files table, and a data-flow
sentence. Merge/dedupe overlapping subsystem reports before writing. -->

### {{Subsystem Name}}

- Purpose: {{2-3 sentences — what it does and why it exists}}
- Key files:
  | File | Role |
  |---|---|
  | `{{path}}` | {{role}} |
- Data flow: {{how data/control enters, moves through, and leaves this subsystem}}

<!-- repeat ### subsection per subsystem -->

## Domain model

<!--
The core data/type model, independent of any one subsystem: central
types/classes/tables, their relationships, where state lives, how it's
persisted and mutated. For behavior-only projects with no real data model
(e.g. a prompt/rules distributor), say so explicitly rather than omitting
the section — name what stands in for "domain" (e.g. a mode flag, a config
schema). -->

{{domain model description}}

## Extension points & public API

<!--
What's meant to be consumed or extended by someone outside the maintainers:
public API surface, plugin/hook/event systems, config surface, env vars,
CLI flags, stable-vs-internal boundary. If there's a documented "how to add
a new X" path, cite it. -->

{{extension points}}

## How it's tested and built

<!--
Test strategy and shape (unit/integration/e2e mix, what's covered hard vs
not at all), CI pipeline, build/release tooling, code-quality gates. Note
what the maintainers clearly consider load-bearing enough to test. -->

{{test/build/CI summary}}

## Gotchas & non-obvious decisions

<!--
The highest-value section. Merge and dedupe every reader's gotchas here.
Each one: what's surprising, why it's not obvious, and (if findable) why it
exists — a linked issue/commit/comment beats a guess. This is what a
newcomer would burn an afternoon rediscovering; that's the bar. -->

- {{gotcha 1, with file path or issue reference}}
- {{gotcha 2}}
- {{gotcha 3}}

## Open questions

<!--
Genuine unknowns after the study — things no reader could resolve from the
source alone (design intent, deprecated-vs-active status of a subsystem,
why an odd pattern exists). Empty list is fine and better than padding. -->

- {{open question, or omit section if genuinely none}}

<!--
## Addenda (gap fills)
Only present if the Verify step (critic + patch agents) found real gaps.
Append critic-sourced patch sections here verbatim, under this heading.
Do not add this heading if there were no patches.
-->
