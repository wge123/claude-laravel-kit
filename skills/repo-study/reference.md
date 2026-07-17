# Repo Study — Reference

Deeper material for cases the SKILL.md workflow doesn't spell out. Read this when
you hit one of the situations below; skip it for the happy path (SKILL.md alone
covers a normal-sized single-language GitHub repo).

## Small-repo escape hatch — sizing it precisely

SKILL.md's rule of thumb: skip the fleet under ~10k LOC or fewer than ~3 real
subsystems. In practice:

- Count LOC with `tokei` (fast, respects `.gitignore`) if installed, else
  `git ls-files | xargs wc -l | tail -1` (slower, includes generated files
  unless you filter them — see Clone hygiene below).
- "Real subsystems" means logical modules with distinct responsibilities, not
  top-level directories. A repo with `src/`, `test/`, `docs/`, `examples/` has
  one real subsystem and three scaffolding dirs — take the escape hatch.
- When you take the escape hatch, still produce the full dossier structure
  (template.md) — just fill it from direct reading instead of reader-agent
  reports. Don't skip sections because the repo is small; a 2k-LOC library
  can still have real gotchas and a real extension surface.
- Borderline call (10-20k LOC, exactly 3 subsystems)? Prefer the fleet — the
  parallel read is cheap and a wrong "this is simple" guess costs a re-study.

## Monorepos and very large repos

The 4-8 subsystem guidance assumes subsystems are roughly comparable in size.
Monorepos break that assumption:

- **Package-boundary subsystems**: if the repo has a workspace manifest
  (`pnpm-workspace.yaml`, `lerna.json`, Cargo workspace, Go multi-module),
  treat each *published* package as a candidate subsystem, not each directory.
  Merge trivial/generated packages (types-only, codegen output) into whichever
  subsystem consumes them rather than giving them their own reader.
- **Sampling over completeness**: past ~15 packages, don't spawn one reader
  per package. Pick the 4-8 packages that are load-bearing (imported by the
  most other packages, or named in the README's "core" section) and note the
  rest as a one-line list under Subsystem map with "not deep-read — leaf
  packages with no internal fan-in."
- **Shared-infra lens**: add a lens for monorepo tooling itself (build
  orchestration — Nx/Turborepo/Bazel — and the versioning/release strategy).
  This is often more load-bearing than any individual package.

## Non-GitHub sources and auth

- GitLab/Bitbucket/self-hosted: the clone command still works, just swap the
  host in the URL. Slug convention stays `<owner>__<repo>` (or
  `<group>__<subgroup>__<repo>` for nested GitLab groups — replace `/` with
  `__` throughout the path).
- Private repos: if `git clone` fails with auth errors, check `gh auth status`
  first (if `gh` is configured, `gh repo clone <owner>/<repo> <path>` picks up
  existing credentials without extra setup). Don't prompt for a token in
  plaintext; if no auth path exists, tell the user and stop rather than
  guessing at credential storage.
- Already-cloned local path passed as the argument: skip Step 1 entirely
  except for deriving the slug from the directory name — don't `pull` a repo
  the user didn't ask to update.

## Clone hygiene (LOC counts, size, vendored code)

- `--filter=blob:none` gets you full history without full blob content up
  front; large individual files still fetch lazily when read. If the repo has
  huge binary assets (game repos, ML weight checkpoints), also consider
  `--filter=blob:limit=1m` to cap per-blob size during the initial pull —
  readers rarely need to read binaries anyway.
- Exclude vendored/generated trees from LOC counts and from subsystem
  candidacy: `vendor/`, `node_modules/`, `third_party/`, `dist/`, `build/`,
  `*.min.js`, `.venv/`, generated protobuf/GraphQL codegen output. A repo that
  "looks like" 200k LOC is often 30k LOC of actual source plus 170k of
  vendored dependencies — check `.gitignore` and any `generated`/`vendor`
  markers before sizing.
- Submodules: `git submodule status` after clone. If a submodule is itself a
  subsystem worth reading, clone it too (`git submodule update --init
  <path>`); if it's a vendored dependency, leave it uninitialized and treat it
  like vendored code.

## Lens customization by stack

The four default lenses (architecture, data-model, extension-points, quality)
are stack-agnostic. Add these when they apply — append to the `LENSES` array
in the workflow, don't replace the defaults:

| Stack / shape | Extra lens prompt |
|---|---|
| Web framework / HTTP service | "Trace the routing/HTTP layer: how a request is matched to a handler, the middleware chain, request/response lifecycle, and where auth/validation hook in." |
| Systems / concurrent code | "Map the concurrency model: threading/async primitives used, shared-state boundaries, where locks or channels live, and any documented invariants about what runs on which thread." |
| CLI tool | "Trace argument parsing → command dispatch → side effects. Note the flag/subcommand surface and how errors/exit codes are surfaced to the user." |
| Compiler / interpreter / parser | "Map the pipeline stages (lex → parse → analyze → codegen/eval or equivalent) and the IR(s) that pass between them." |
| ML / data pipeline | "Trace the data pipeline: ingestion → transform → training/inference → output, and where config (hyperparameters, feature definitions) lives." |
| Infra / IaC | "Map what gets provisioned, in what order, and what state is tracked externally (Terraform state, k8s manifests) vs. computed at apply-time." |
| Plugin-distributor (repo's product *is* a ruleset/config shipped to N hosts) | "Map the delivery mechanisms: how many distinct host integrations exist, what the single source of truth is, and how consistency between copies is enforced (or isn't)." |

## Re-studying after upstream changes

`git -C <clone> pull` then re-run the skill overwrites the dossier (per Study
README convention) — there's no diffing built into the workflow. If the user
wants to know *what changed* since the last study rather than a fresh dossier:

- Read the old dossier's frontmatter `commit:` field, then
  `git -C <clone> log --oneline <old-commit>..HEAD` for the delta.
- For a small delta (a few dozen commits touching a couple subsystems), it's
  faster to read the diff directly in the main loop and patch just the
  affected dossier sections than to re-run the full fleet.
- For a large delta or a major-version bump, treat it as a fresh study —
  stale subsystem boundaries from the old dossier can mislead more than they
  save.

## Failure modes

- **Empty or malformed reader report**: `parallel()` returning `null`/`undefined`
  for a slot (agent errored, timed out, or returned unparseable structured
  output) — the workflow already filters these with `.filter(Boolean)` before
  synthesis. If more than 1-2 reports are missing, don't silently synthesize
  from a degraded set — re-run just the missing readers before Step 4.
- **Readers contradict each other** (e.g. architecture lens and a subsystem
  reader disagree about who owns a piece of state): the synthesize prompt
  already instructs "prefer the more specific, file-cited claim" — if neither
  cites a path, that's itself worth a line in Open questions rather than a
  confident-sounding guess.
- **Workflow tool unavailable in this session**: fall back to sequential
  `agent()` calls (or, for a small repo, direct reading) rather than blocking
  on the tool. Note in the dossier's synthesis that it wasn't fleet-produced
  if the user might expect fleet-depth.
- **Critic finds gaps but patch agents also come back empty**: don't force an
  `## Addenda` heading with nothing under it (template.md's comment already
  says this — worth restating: only add the heading if patches is non-empty).

## Dossier quality bar (what makes a bad dossier)

- Sections with no file paths cited — a claim like "the router dispatches to
  handlers" without a path is unverifiable and not worth the section.
- Gotchas that are generic to the language/framework rather than specific to
  this repo ("uses async/await" is not a gotcha; "the retry loop in
  `client.go:142` silently swallows the last error before returning nil" is).
- A one-paragraph summary that just restates the README's tagline instead of
  synthesizing what the fleet actually found underneath it.
- Open Questions used as a dumping ground for things a reader was simply too
  lazy to look up, rather than genuine unknowns.
