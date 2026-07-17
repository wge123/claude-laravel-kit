// laravel-branch-review — multi-lens review of the current branch's diff, with
// every finding adversarially verified before it's reported.
//
// This is the flagship starter workflow AND a template: copy it, swap the
// DIMENSIONS list, and you have a review workflow for any stack. The shape is
// the canonical "pipeline by default" pattern from the Workflow docs — each
// dimension's findings get verified the moment that dimension finishes, so a
// slow lens never holds up a fast one.
//
// Run it:  Workflow tool, name "laravel-branch-review"
//   optional args: { base: "main" }  (the branch/ref to diff against; default main)

export const meta = {
  name: 'laravel-branch-review',
  description: 'Review the current branch diff across Laravel-specific lenses (Eloquent/N+1, security, Livewire/Blade, migrations, tests), then adversarially verify each finding before reporting.',
  whenToUse: 'Reviewing a Laravel feature branch before opening a PR. args: { base: "<ref>" } to change the diff base (default "main").',
  phases: [
    { title: 'Review', detail: 'one agent per lens over the branch diff' },
    { title: 'Verify', detail: 'adversarial check per finding' },
  ],
}

const base = (args && args.base) || 'main'

// One reviewer per lens. Each is deliberately narrow — a focused prompt finds
// more than a "review everything" prompt. Add/remove lenses to retarget.
const DIMENSIONS = [
  {
    key: 'eloquent-n+1',
    prompt:
      'Eloquent & query performance: N+1 queries (accessing a relation in a loop without eager-loading), missing `with()`, queries inside Blade/Livewire render, `all()` where a paginate/chunk is needed, missing indexes implied by new where-clauses, mass-assignment (`$fillable`/`$guarded`) gaps.',
  },
  {
    key: 'security',
    prompt:
      'Security: unvalidated request input reaching queries/filesystem, missing `authorize()`/policy checks on controllers & Livewire actions, mass-assignment of sensitive columns, raw DB expressions with user input (SQL injection), unescaped `{!! !!}` in Blade (XSS), missing CSRF on non-GET routes, secrets hardcoded in the diff.',
  },
  {
    key: 'livewire-blade',
    prompt:
      'Livewire & Blade: public properties holding untrusted/oversized state, missing validation in Livewire actions, `wire:model` on sensitive fields, business logic in Blade, N+1 triggered by computed properties re-running each render, missing `wire:key` in loops.',
  },
  {
    key: 'migrations',
    prompt:
      'Migrations & schema: non-reversible migrations without a `down()`, column drops/renames that will break running code (no zero-downtime path), missing `nullable()`/default on a new NOT NULL column added to a populated table, foreign keys without indexes, data-loss operations.',
  },
  {
    key: 'tests',
    prompt:
      'Test coverage: new service/controller/job/command logic with no accompanying Pest/PHPUnit test, changed business rules whose existing tests were not updated, assertions that would pass even if the feature were broken.',
  },
]

const FINDINGS = {
  type: 'object',
  properties: {
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          file: { type: 'string' },
          line: { type: 'integer' },
          severity: { type: 'string', description: 'critical | high | medium | low' },
          title: { type: 'string' },
          detail: { type: 'string' },
          failure: { type: 'string', description: 'concrete scenario where this bites' },
        },
        required: ['file', 'severity', 'title', 'failure'],
      },
    },
  },
  required: ['findings'],
}

const VERDICT = {
  type: 'object',
  properties: {
    real: { type: 'boolean' },
    reason: { type: 'string' },
    severity: { type: 'string', description: 'corrected severity if the reviewer over/under-rated it' },
  },
  required: ['real', 'reason'],
}

// pipeline(): each dimension flows Review -> Verify independently, no barrier.
const results = await pipeline(
  DIMENSIONS,
  // Stage 1 — review this lens over the branch diff.
  d =>
    agent(
      `Review ONLY the diff of the current git branch against \`${base}\` (run \`git diff ${base}...HEAD\` and read the changed files for context). Lens: ${d.prompt}\n\n` +
        `Report only issues you can anchor to a changed line with a concrete failure scenario. Do not report pre-existing issues outside the diff, style nits, or hypotheticals. If the diff is clean for this lens, return an empty findings array.`,
      { label: `review:${d.key}`, phase: 'Review', schema: FINDINGS }
    ),
  // Stage 2 — adversarially verify every finding this lens produced.
  (review, d) =>
    parallel(
      (review?.findings || []).map(f => () =>
        agent(
          `You are a skeptical senior Laravel reviewer. Try to REFUTE this finding by reading the actual code. Default to real=false unless it clearly survives scrutiny (e.g. the "N+1" is actually eager-loaded elsewhere, the "missing authorize" is covered by middleware, the input is already validated upstream).\n\n` +
            `Finding (${d.key}): ${f.file}${f.line ? ':' + f.line : ''} [${f.severity}] ${f.title}\n${f.detail || ''}\nClaimed failure: ${f.failure}`,
          { label: `verify:${f.file}`, phase: 'Verify', schema: VERDICT }
        ).then(v => ({ ...f, lens: d.key, verdict: v }))
      )
    )
)

// Flatten, drop refuted findings, rank by severity.
const order = { critical: 0, high: 1, medium: 2, low: 3 }
const confirmed = results
  .flat()
  .filter(Boolean)
  .filter(f => f.verdict?.real)
  .map(f => ({ ...f, severity: f.verdict?.severity || f.severity }))
  .sort((a, b) => (order[a.severity] ?? 9) - (order[b.severity] ?? 9))

log(`${confirmed.length} confirmed findings across ${DIMENSIONS.length} lenses (base: ${base})`)
return { base, confirmed }
