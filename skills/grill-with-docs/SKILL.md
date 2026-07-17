---
name: grill-with-docs
description: A relentless interview to sharpen a plan or design, which also creates docs (ADRs and glossary) as we go. Use when the user says "grill with docs" or wants a plan stress-tested AND the decisions recorded as ADRs/glossary entries.
---

Run a `/grilling` session. Additionally, as each decision is settled during the interview, record it as documentation:

- Write each significant decision as an ADR (context, decision, consequences) under the project's docs/adr/ directory (create it if missing, numbered sequentially).
- Maintain a glossary file (docs/glossary.md) of domain terms that come up, each with the definition we agreed on.
- Keep the docs in sync as answers revise earlier decisions — supersede, don't silently rewrite (see reference.md).

## Bundled resources

- `template.md` — fill-in skeleton for one ADR and one glossary entry (the two file types this skill produces). Copy the relevant part each time a decision or term is settled.
- `reference.md` — when an ADR is warranted vs skippable, numbering/status-lifecycle rules, glossary conventions, and the edge-case table (reversed decisions, multi-decision answers, duplicate terms). Read it when a situation isn't a straightforward "one answer, one new ADR."
- `examples/sample.md` — one worked ADR + glossary entry pair, filled from template.md. Read it if it's unclear how much detail a section needs.
- `scripts/validate.sh <docs-dir>` — checks a project's `docs/adr/` and `docs/glossary.md` for numbering, required sections, valid Status values, and duplicate/empty glossary entries. Run it after a grilling session to sanity-check what got written.
