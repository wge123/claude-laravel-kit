---
name: repo-study
description: Clone a GitHub repo into ~/Developer/Study and deeply understand it via a multi-agent workflow — inline scout, parallel subsystem deep-reads, cross-cutting lenses, synthesis into a dossier. Use when the user says "study <repo>", "understand this repo", "look into <github url>", or "/repo-study <url-or-owner/repo>".
---

# Repo Study

Clone a third-party repo into the study area, understand it with an agent fleet, and produce a durable dossier. Invoking this skill is explicit opt-in for the Workflow tool.

## Conventions

- Study area: `~/Developer/Study/` (see its README).
- Clone path: `~/Developer/Study/<owner>__<repo>/`
- Dossier path: `~/Developer/Study/.dossiers/<owner>__<repo>.md`

## Bundled resources

- `template.md` — the dossier skeleton with placeholder slots and fill-in comments. The synthesize prompt in Step 3 already encodes this structure; use `template.md` directly when writing without the fleet (small-repo escape hatch) or when patching a dossier by hand.
- `examples/sample.md` — one complete worked dossier (fictional small repo) showing the expected density and voice. Read it once before your first study, or whenever a section feels too thin or too vague.
- `reference.md` — read when you hit an edge case: sizing the escape hatch precisely, monorepos/huge repos, private or non-GitHub sources, clone hygiene (vendored code, submodules, huge blobs), the lens-customization table by stack, re-studying after upstream changes, or a failure mode (empty reader report, contradicting readers, no Workflow tool).
- `scripts/validate.sh <dossier.md>` — run against the written dossier before Step 5's summary. Checks frontmatter, required headings, a non-empty Gotchas section, no leftover `{{placeholders}}`, and warns on thin path-citation density. Exit 0 = pass (warnings still print).

## Step 1 — Resolve and clone

1. Parse the argument into `owner/repo` (accept full GitHub URLs, `owner/repo`, or a bare local path if already cloned). Slug = `<owner>__<repo>`.
2. If the clone already exists, `git -C <clone> pull --ff-only` instead of recloning (ask before discarding local state if pull fails).
3. Otherwise clone with full history but lazy blobs for speed:
   `git clone --filter=blob:none https://github.com/<owner>/<repo>.git ~/Developer/Study/<slug>`

## Step 2 — Inline scout (main loop, cheap)

Gather just enough to plan the fleet — do not deep-read here:

- `README.md`, top-level docs, `CONTRIBUTING.md` if present
- Layout: `find <clone> -maxdepth 2 -type d | grep -v node_modules | grep -v .git` (or `tree -L 2`)
- Stack + size: dependency manifests (composer.json / package.json / go.mod / Cargo.toml / pyproject.toml), and LOC per top-level dir (`git ls-files | xargs wc -l` style, or `tokei`/`cloc` if installed)
- Activity: `git log --oneline -15` and `git shortlog -sn | head -5`

From this, write down:
- A one-paragraph hypothesis of what the project is and how it's shaped
- A list of **4–8 subsystems** (top-level dirs or logical modules), each with its root path(s) and a one-line guess at its role

**Small-repo escape hatch:** if the repo is under ~10k LOC or has fewer than ~3 real subsystems, skip the fleet — read it directly in the main loop and fill `template.md` yourself. See `reference.md` for precise sizing and borderline calls.

## Step 3 — Agent fleet (Workflow)

Run the workflow below with `args = { repoPath, slug, dossierPath, projectSummary, subsystems: [{name, paths, roleGuess}] }`. Adapt lenses to the stack — append to `LENSES`, don't replace the defaults; see `reference.md`'s lens table for the full stack → prompt mapping (web frameworks, systems/concurrent code, CLIs, compilers, ML pipelines, IaC, plugin-distributors).

```js
export const meta = {
  name: 'repo-study',
  description: 'Deep-read a cloned repo: subsystem readers + cross-cutting lenses, then synthesize a dossier',
  phases: [
    { title: 'Read', detail: 'one reader per subsystem + cross-cutting lenses' },
    { title: 'Synthesize', detail: 'merge findings into dossier' },
    { title: 'Verify', detail: 'completeness critic + gap fills' },
  ],
}

// args may arrive JSON-encoded as a string — normalize before use
const A = typeof args === 'string' ? JSON.parse(args) : args

const READER_SCHEMA = {
  type: 'object',
  required: ['name', 'purpose', 'keyFiles', 'dataFlow', 'patterns', 'gotchas'],
  properties: {
    name: { type: 'string' },
    purpose: { type: 'string', description: '2-3 sentences: what this subsystem does and why it exists' },
    keyFiles: { type: 'array', items: { type: 'object', required: ['path', 'role'], properties: { path: { type: 'string' }, role: { type: 'string' } } } },
    dataFlow: { type: 'string', description: 'how data/control enters, moves through, and leaves this subsystem' },
    patterns: { type: 'array', items: { type: 'string' }, description: 'design patterns, idioms, conventions used' },
    dependencies: { type: 'array', items: { type: 'string' }, description: 'other subsystems or external libs this leans on' },
    gotchas: { type: 'array', items: { type: 'string' }, description: 'surprising, non-obvious, or fragile things a newcomer would miss' },
    openQuestions: { type: 'array', items: { type: 'string' } },
  },
}

const LENSES = [
  { key: 'architecture', prompt: 'Trace the END-TO-END architecture: entry points, boot/startup sequence, the main request/command/event lifecycle from input to output. Name the load-bearing abstractions and where they live.' },
  { key: 'data-model', prompt: 'Map the core domain/data model: central types/classes/tables, their relationships, where state lives, how it is persisted and mutated.' },
  { key: 'extension-points', prompt: 'Find how this project is meant to be extended or embedded: public API surface, plugin/hook/event systems, configuration, what is stable vs internal.' },
  { key: 'quality', prompt: 'Assess how the project is built and verified: test strategy and coverage shape, CI, build/release tooling, code-quality conventions. Note what they test hard vs not at all.' },
]

const readerPrompt = (target, kind) => `You are studying the repository at ${A.repoPath} (read-only — do not modify anything).
Project context: ${A.projectSummary}
${kind === 'subsystem'
  ? `Deep-read the "${target.name}" subsystem rooted at: ${target.paths.join(', ')}. Its suspected role: ${target.roleGuess}. Read the actual source, not just file names — follow the important call paths.`
  : target.prompt}
Report as structured output. Cite concrete file paths (repo-relative). Prefer depth on what is load-bearing over breadth.`

phase('Read')
const [subsystemReports, lensReports] = await parallel([
  () => parallel(A.subsystems.map(s => () =>
    agent(readerPrompt(s, 'subsystem'), { label: `read:${s.name}`, phase: 'Read', schema: READER_SCHEMA }))),
  () => parallel(LENSES.map(l => () =>
    agent(readerPrompt(l, 'lens'), { label: `lens:${l.key}`, phase: 'Read', schema: READER_SCHEMA }))),
])
const reports = [...(subsystemReports || []), ...(lensReports || [])].filter(Boolean)

phase('Synthesize')
const dossier = await agent(`You are writing a study dossier for the repository at ${A.repoPath}.
Project context: ${A.projectSummary}
Here are structured reports from readers who each studied one subsystem or cross-cutting lens:
${JSON.stringify(reports, null, 2)}
Write the complete dossier as Markdown and return it as your final text (raw markdown, no preamble). Structure:
# <project> — Study Dossier
## What it is (one paragraph)
## Architecture (end-to-end flow, load-bearing abstractions, with file paths)
## Subsystem map (one subsection per subsystem: purpose, key files table, data flow)
## Domain model
## Extension points & public API
## How it's tested and built
## Gotchas & non-obvious decisions (the highest-value section — merge and dedup all reader gotchas)
## Open questions
Resolve contradictions between readers by preferring the more specific, file-cited claim. Every section must cite real paths.`,
  { label: 'synthesize', phase: 'Synthesize' })

phase('Verify')
const critique = await agent(`Repository: ${A.repoPath}. Here is a draft study dossier:
---
${dossier}
---
You have read access to the repo. Find the 0-3 most important GAPS: subsystems or mechanisms that are load-bearing in the actual code but missing or wrong in the dossier. Verify against source before claiming a gap. Return only genuine, important gaps.`,
  { label: 'critic', phase: 'Verify', schema: { type: 'object', required: ['gaps'], properties: { gaps: { type: 'array', items: { type: 'object', required: ['topic', 'why'], properties: { topic: { type: 'string' }, why: { type: 'string' } } } } } } })

let patches = []
if (critique && critique.gaps.length) {
  patches = (await parallel(critique.gaps.map(g => () =>
    agent(`Repository: ${A.repoPath}. The study dossier is missing: "${g.topic}" (${g.why}). Research exactly this in the source and return a self-contained Markdown section (## heading) covering it, citing file paths.`,
      { label: `gap:${g.topic.slice(0, 30)}`, phase: 'Verify' })))).filter(Boolean)
}

return { dossier, patches, reportCount: reports.length }
```

## Step 4 — Write the dossier

The target shape is `template.md` — the synthesize prompt in Step 3 already produces that structure; this step just assembles and writes it.

1. Take `dossier` from the workflow result; append any `patches` under a `## Addenda (gap fills)` heading (only add that heading if `patches` is non-empty).
2. Prepend frontmatter:
   ```yaml
   ---
   repo: <owner>/<repo>
   studied: <today YYYY-MM-DD>
   commit: <git rev-parse --short HEAD of the clone>
   ---
   ```
3. Write to `~/Developer/Study/.dossiers/<slug>.md` (overwrite if re-studying).
4. Run `scripts/validate.sh ~/Developer/Study/.dossiers/<slug>.md`. Fix any `FAIL` before Step 5 (missing headings, empty Gotchas, leftover placeholders); `WARN`s (e.g. thin path-citation density) are a judgment call.

## Step 5 — Report and close the loop

- Give the user a tight summary: what the project is, the 3–5 most useful findings, and the dossier path.
- Offer (opt-in, one line each):
  - Delete the clone if they only wanted the understanding, keep it if they'll read along.
