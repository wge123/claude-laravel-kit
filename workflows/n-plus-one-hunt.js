// n-plus-one-hunt — sweep a Laravel app for N+1 query patterns and verify each
// against the relationships actually accessed, so you report real N+1s, not
// every loop that happens to touch a model.
//
// pipeline(): each surface (controllers, Livewire, Blade, resources) flows
// Hunt -> Verify independently. The verify stage is what makes this useful —
// a naive grep for "foreach ... ->" is mostly false positives; the verifier
// reads the code to confirm the relation is lazy-loaded on each iteration.
//
// Run it:  Workflow tool, name "n-plus-one-hunt"
//   optional args: { path: "app/" }

export const meta = {
  name: 'n-plus-one-hunt',
  description: 'Sweep a Laravel app for N+1 query patterns across controllers, Livewire, Blade, and API resources, verifying each candidate against the actual relationship access before reporting.',
  whenToUse: 'Chasing query-count/perf problems in a Laravel app, or hardening before a traffic spike. args: { path: "<dir>" } (default "app/" + "resources/views/").',
  phases: [
    { title: 'Hunt', detail: 'per-surface candidate N+1 detection' },
    { title: 'Verify', detail: 'confirm the relation is really lazy-loaded in a loop' },
  ],
}

const root = (args && args.path) || 'app/ and resources/views/'

const SURFACES = [
  { key: 'controllers', prompt: 'Controllers & Services: a collection fetched, then a relation accessed inside a foreach/map/each without prior eager-loading.' },
  { key: 'livewire', prompt: 'Livewire components: render()/computed properties iterating a collection and touching relations; relations re-fetched every render.' },
  { key: 'blade', prompt: 'Blade views: `@foreach` over a collection accessing `$item->relation->...` where the relation was not eager-loaded by the caller.' },
  { key: 'resources', prompt: 'API Resources / transformers: `whenLoaded` missing, or relations accessed in a resource collection without the controller eager-loading them.' },
]

const CANDIDATES = {
  type: 'object',
  properties: {
    candidates: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          file: { type: 'string' },
          line: { type: 'integer' },
          relation: { type: 'string', description: 'the relation accessed in the loop, e.g. $order->customer' },
          loopSource: { type: 'string', description: 'where the collection came from (the query)' },
        },
        required: ['file', 'relation'],
      },
    },
  },
  required: ['candidates'],
}

const VERDICT = {
  type: 'object',
  properties: {
    real: { type: 'boolean' },
    reason: { type: 'string' },
    fix: { type: 'string', description: 'the eager-load to add, e.g. ->with(\'customer\')' },
  },
  required: ['real', 'reason'],
}

const results = await pipeline(
  SURFACES,
  // Stage 1 — hunt candidates on this surface.
  s =>
    agent(
      `Hunt for N+1 query candidates in \`${root}\`. Surface: ${s.prompt}\n\nRead the code — for each candidate, capture the relation accessed in the loop AND where the looped collection was queried (so a verifier can check whether it was eager-loaded). Return an empty array if none.`,
      { label: `hunt:${s.key}`, phase: 'Hunt', schema: CANDIDATES }
    ),
  // Stage 2 — verify each candidate is a REAL N+1.
  (found, s) =>
    parallel(
      (found?.candidates || []).map(c => () =>
        agent(
          `Confirm whether this is a REAL N+1. Trace the query that produced the collection: is \`${c.relation}\` eager-loaded (via \`with()\`, \`load()\`, \`$with\`, or a global scope) before the loop? If it IS eager-loaded, real=false. If the loop runs a query per iteration, real=true and give the exact eager-load to add.\n\n` +
            `Candidate (${s.key}): ${c.file}${c.line ? ':' + c.line : ''}\nRelation in loop: ${c.relation}\nCollection source: ${c.loopSource || 'unknown — trace it'}`,
          { label: `verify:${c.file}`, phase: 'Verify', schema: VERDICT }
        ).then(v => ({ ...c, surface: s.key, verdict: v }))
      )
    )
)

const confirmed = results
  .flat()
  .filter(Boolean)
  .filter(c => c.verdict?.real)
  .map(c => ({ file: c.file, line: c.line, relation: c.relation, surface: c.surface, fix: c.verdict?.fix, reason: c.verdict?.reason }))

log(`${confirmed.length} confirmed N+1 patterns (false positives dropped in Verify)`)
return { confirmed }
