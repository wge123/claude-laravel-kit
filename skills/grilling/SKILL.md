---
name: grilling
description: Interview the user relentlessly about a plan or design, one question at a time. Use when the user says "grill me", asks to be interviewed about a plan, or wants a design stress-tested through live Socratic questioning before building. Not for a written ranked risk report (use strategy-red-team). If the user wants decisions recorded as ADRs/glossary entries as we go, use grill-with-docs instead.
---

Interview me relentlessly about every aspect of this plan until we reach a shared understanding. Walk down each branch of the design tree, resolving dependencies between decisions one-by-one. For each question, provide your recommended answer.

Ask the questions one at a time, waiting for feedback on each question before continuing. Asking multiple questions at once is bewildering.

If a *fact* can be found by exploring the codebase, look it up rather than asking me. The *decisions*, though, are mine — put each one to me and wait for my answer.

Do not enact the plan until I confirm we have reached a shared understanding.

## Bundled resources
- `template.md` — the exact shape for a question turn and the closing recap turn. Follow it for every turn.
- `reference.md` — read when unsure what to ask next or how to handle an answer: fact-vs-decision test, the question-domain checklist (data model, failure modes, concurrency, security, rollback, etc.), how to handle "I don't know"/contradictions/skip-ahead, when to stop, and anti-patterns to avoid.
- `examples/sample.md` — one short worked session showing the turn shapes applied to a real plan.
- `scripts/validate.sh <file>` — run against a saved transcript/recap (turns separated by `---`, matching `examples/sample.md`'s convention) to catch firehose questions, bare questions with no recommendation, a closing turn missing `Decisions locked in:`, or leftover template placeholders. Useful when a session gets pasted into a synthesis note or reviewed after the fact — not needed for a live back-and-forth.
