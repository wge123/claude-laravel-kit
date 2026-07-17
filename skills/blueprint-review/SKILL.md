---
name: blueprint-review
description: "Multi-expert adversarial review of implementation blueprints. Detects the project's stack, dispatches matching domain-expert agents in parallel (e.g. Laravel/Livewire/Alpine/Bootstrap/CSS for web, typescript/python/go/rust reviewers for others), consolidates findings, then auto-fixes CRITICAL and HIGH issues in the blueprint. Use after creating a blueprint or plan."
argument-hint: "[path to blueprint] — e.g. plans/cell-type-registry.md"
---

<objective>
Review an implementation blueprint by dispatching domain-expert agents in parallel, each checking for stack-specific issues the others would miss. Consolidates findings into a severity-ranked report, then APPLIES fixes directly to the blueprint — leaving it ready to execute.

This skill is **stack-aware**: it inspects the blueprint and the project to decide which expert reviewers are relevant, then orchestrates them plus a general architecture pass. Each expert reads official documentation (where applicable) before reviewing — they don't rely on training knowledge alone. After collecting all findings, the skill edits the blueprint to resolve CRITICAL and HIGH issues automatically.
</objective>

<quick_start>
**Single file mode** (default):
1. Read the blueprint file (from argument or ask for path)
2. Detect the project's stack and select matching expert agents
3. Dispatch relevant expert agents in parallel against the blueprint
4. Collect results, deduplicate, rank by severity, present consolidated report
5. Apply all CRITICAL and HIGH fixes to the blueprint file
6. Append a one-line "Reviewed by" footnote to the blueprint (full report stays in chat)

**Batch mode** (when argument is a directory):
1. Glob for `*.md` plan files in the directory
2. Launch one review Agent per plan file, all in parallel (max 4 concurrent)
3. Each agent runs the full expert review pipeline independently
4. Collect results, report which plans passed and which have issues
</quick_start>

<batch_mode>
When the argument is a **directory path** instead of a single file, switch to batch mode:

1. **Discover** — Use Glob to find all `*.md` files in the directory. Exclude any files that are clearly not blueprints (e.g., `README.md`, `*-log.md`).
2. **Report** — List the files found: "Found N plan files, will review N in parallel."
3. **Dispatch** — Launch one Agent per plan file using the Agent tool. Each agent runs the FULL review pipeline (steps 1-6 below) independently on its assigned plan. Launch up to 4 agents concurrently.

**Agent prompt template for each plan:**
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

4. **Collect** — Wait for all review agents. Present a batch summary in `template.md`'s Variant 2 shape (one row per plan, indexing each file's own Variant 1 report). If an agent didn't return for a file, mark it "Failed" in the Status column rather than blocking the rest — see `reference.md` "Partial batch failure".

### Batch Examples

```
/blueprint-review plans/                          # Review all plans in plans/
/blueprint-review code-review/reviews/ui-inventory/plans/  # Review specific directory
/blueprint-review plans/ui-button-styles.md       # Review single plan (existing behavior)
```
</batch_mode>

<mandatory_steps>

<step_1_read_blueprint>
Read the blueprint file specified in the argument. If no argument provided, ask the user for the path.

Also identify any referenced design docs, planning docs, or source files mentioned in the blueprint — these will be passed to each expert agent as context.
</step_1_read_blueprint>

<step_2_identify_relevant_experts>
Not every expert is relevant to every blueprint. First **detect the stack**, then select only the experts whose domain is touched.

**Detecting the stack:** combine signals from (a) the blueprint's content — frameworks, file extensions, and APIs it mentions; (b) the project itself — look for stack markers like `composer.json` (PHP/Laravel), `package.json` (JS/TS), `pyproject.toml`/`requirements.txt` (Python), `go.mod` (Go), `Cargo.toml` (Rust), `pom.xml`/`build.gradle` (Java/Kotlin), `CMakeLists.txt` (C++). A blueprint in a TypeScript/Bun project pulls TS reviewers; one in a Laravel project pulls the web-stack experts.

**Expert selection** — the full 15-row trigger table lives in `reference.md` ("Expert Selection Table"); read it now to pick your set. Two rules that don't need the table:

- **Project-local agents** (`laravel-expert-reviewer`, `livewire-expert-reviewer`, `alpine-expert-reviewer`, `bootstrap-expert-reviewer`, `css-expert-reviewer`) only exist if the project defines them under its own `.claude/agents/` — check before dispatching one, and fall back to `code-reviewer` for that domain if it isn't defined there.
- **Always include at least 2 reviewers.** A lone domain expert pairs with its closest neighbor (Livewire ↔ Alpine) or with `architect`/`security-reviewer`. If nothing stack-specific fits, fall back to `code-reviewer` + `architect`.
</step_2_identify_relevant_experts>

<step_3_dispatch_agents>
Launch all selected expert agents IN PARALLEL using the Agent tool. Each agent gets the same prompt structure:

```
Review the implementation blueprint at [PATH].

Also read these referenced docs for context:
- [list design docs mentioned in blueprint]
- [list source files mentioned in blueprint that the agent should read]

Focus exclusively on [DOMAIN] issues. Other experts are reviewing other domains in parallel — don't duplicate their work.

Report findings using your standard output format with CRITICAL/HIGH/MEDIUM severity levels.

Keep the report concise — under 500 words. Only report actual issues, not confirmations of correct patterns.
```

**Agent dispatch — model selection:**
- The **primary** language/framework expert(s) for the blueprint's core concern → model: opus (these catch the highest-impact issues). For a Laravel/Livewire plan that's `laravel-expert-reviewer` + `livewire-expert-reviewer`; for a TypeScript plan it's `typescript-reviewer`; for Python it's `python-reviewer`; etc.
- **Secondary / supporting** experts (UI layer, style, or cross-cutting reviewers like `alpine-expert-reviewer`, `bootstrap-expert-reviewer`, `css-expert-reviewer`, `code-reviewer`) → model: sonnet (sufficient for their domain).
</step_3_dispatch_agents>

<step_4_architecture_review>
While expert agents run, perform a general architecture review yourself. Check:

- **Dependency graph correctness** — are there hidden dependencies between steps?
- **File conflicts** — do multiple steps modify the same file? Is the order safe?
- **Rollback feasibility** — can each step actually be rolled back independently?
- **Scope creep** — are steps doing more than their stated goal?
- **Missing steps** — is anything implied but not explicitly planned?
- **Completeness** — does every step have context brief, tasks, verification, exit criteria, rollback?
</step_4_architecture_review>

<step_5_consolidate>
Collect all expert reports and your architecture findings. Produce a single consolidated report:

1. **Deduplicate** — if two experts flag the same issue, keep the more detailed version
2. **Cross-reference** — check if one expert's finding contradicts another's (e.g., CSS expert says "add text-align" but Bootstrap expert says "that conflicts with utilities")
3. **Rank by severity** — CRITICAL > HIGH > MEDIUM > LOW
4. **Group by step** — organize findings by which blueprint step they affect
5. **Count** — provide a summary table of findings per severity

Use the consolidated output format below.
</step_5_consolidate>

<step_6_apply_fixes>
After presenting the consolidated report, IMMEDIATELY apply all CRITICAL and HIGH fixes to the blueprint file. Do not ask for permission — the whole point of this skill is to leave the blueprint in a ready-to-execute state.

**Fix application rules:**

1. **CRITICAL fixes are mandatory** — apply all of them. A blueprint with unresolved CRITICAL issues cannot be executed.

2. **HIGH fixes are applied by default** — apply all HIGH fixes unless applying one would contradict another expert's finding (see Cross-Expert Conflicts). In that case, pick the safer option and document the trade-off in the blueprint.

3. **MEDIUM fixes are applied if the edit is surgical** — if the fix is a single-line change or a word swap (e.g., `--bs-danger` → `--color-danger`, `{!! !!}` → `{{ }}`), apply it. If the fix requires restructuring a step or adding new content, add a note in the relevant step instead: `**Review note (M3):** [description of what the implementer should watch for]`.

4. **Never change the blueprint's architecture** — fixes modify task instructions, code templates, snippets, and verification commands within existing steps. They do NOT add/remove/reorder steps, change the dependency graph, or alter design decisions (D1-D6) unless a CRITICAL finding proves a design decision wrong. See `reference.md` "Fix-Application Decision Table" and "Cross-Expert Conflict Resolution" for the edge cases these four rules compress (contradicting experts, re-reviewing an already-footnoted file, LOW findings).

5. **Track what was fixed — ONE LINE only.** The detailed findings live in your chat report; the blueprint gets a single-line footnote so it stays lean (these files are loaded into context repeatedly). Append (or, on a re-review, replace the existing footnote with) one italic line at the bottom of the blueprint:
   ```markdown
   ---
   _Reviewed by /blueprint-review on [date] ([experts]) — N CRITICAL, N HIGH, N MEDIUM applied. See chat report for details._
   ```
   Do NOT append a per-finding table or a multi-paragraph "Review Applied" section to the blueprint. If a prior run left a full table, collapse it to this one-liner. The full severity-ranked report belongs in the chat output (see Output Format), not in the file.

6. **Use the Edit tool** — make targeted edits to the blueprint file. Do not rewrite the entire file.
</step_6_apply_fixes>

</mandatory_steps>

<output_format>
Present the consolidated report in `template.md`'s Variant 1 shape:
Summary table, Experts Dispatched, CRITICAL/HIGH/MEDIUM Findings,
Cross-Expert Conflicts, Architecture Review, Recommendation, Fixes
Applied. Read `template.md` for the exact section order and inline
guidance on what belongs in each — don't reconstruct it from memory,
the placeholder comments there cover cases (e.g. "no findings in this
category", LOW findings) this summary doesn't restate. `examples/
sample.md` shows one filled end to end if it's faster to copy-adapt.
</output_format>

<tips>
- If the blueprint references source files, pass those paths to the experts so they can read current code
- For large blueprints (8+ steps), consider highlighting which steps each expert should focus on
- If an expert returns "No Issues Found" for all categories, that's valuable signal — include it in the report
- The architecture review often catches dependency issues that individual experts miss (they focus on their domain, not step ordering)
- After applying fixes, re-read the modified sections to verify the edits are coherent with surrounding content
- If a fix touches a code snippet, ensure the snippet is still syntactically valid after the edit
</tips>

<bundled_resources>
- **`template.md`** — the chat-output report shell: Variant 1 (single-file, `<output_format>` above) and Variant 2 (batch summary). Read it before step_5 consolidation so the section order and placeholder guidance (LOW findings, empty categories) come from the file, not memory.
- **`reference.md`** — the decision rules step_2 and step_6 compress: the full 15-row expert-selection table, the fix-application decision table (severity → action, re-review handling), cross-expert conflict resolution heuristics, and a failure-modes table (agent timeout, empty batch dir, unstructured blueprint, partial batch failure, etc.). Read it whenever step_2 or step_6 hits a case the short version in this file doesn't cover.
- **`examples/sample.md`** — one complete single-file review (`redis-session-store.md`, TypeScript/Express, 1 CRITICAL/2 HIGH/1 MEDIUM) showing the full chat report plus the exact footnote left in the blueprint file. Read this if it's faster to copy-adapt than assemble from `template.md`.
- **`scripts/validate.sh <blueprint.md>`** — read-only post-review check: footnote present exactly once and near the end of the file, no leftover full-report headings or Summary table left in the blueprint body. Run it after step_6 as a final sanity check that the file-side edit (footnote + fixes) matches the "one line only" contract, and again any time you're re-reviewing a file that already carries a footnote.
</bundled_resources>
