// test-gap-hunt — find Laravel classes with meaningful logic but no test, rank
// by risk, and PROPOSE (never write) the tests worth adding.
//
// Two phases with a barrier between them: we need ALL untested classes gathered
// before ranking, because "risk" is relative across the whole set. That's the
// legitimate case for parallel()+barrier rather than pipeline().
//
// Run it:  Workflow tool, name "test-gap-hunt"
//   optional args: { path: "app/Services" }  (narrow the scan; default app/)

export const meta = {
  name: 'test-gap-hunt',
  description: 'Find Laravel classes with real logic but no test coverage, rank by risk, and propose the highest-value missing tests (proposal only — writes nothing).',
  whenToUse: 'Auditing test coverage in a Laravel repo before a release or after inheriting code. args: { path: "<dir>" } to narrow scope (default "app/").',
  phases: [
    { title: 'Scan', detail: 'parallel scanners map untested classes' },
    { title: 'Rank', detail: 'score gaps by risk, propose tests' },
  ],
}

const root = (args && args.path) || 'app/'

// Split the scan by class type so each scanner has a focused, cheap job.
const KINDS = [
  { key: 'services', prompt: 'Service/Action classes (app/Services, app/Actions) — business logic, calculations, orchestration.' },
  { key: 'jobs-commands', prompt: 'Queued Jobs, Console Commands, Listeners, Observers — anything with a handle()/__invoke() doing real work.' },
  { key: 'models', prompt: 'Eloquent models — custom scopes, accessors/mutators, computed attributes, and methods beyond plain relations.' },
  { key: 'http', prompt: 'Controllers, Form Requests, Livewire components — validation rules and action methods with branching logic.' },
]

const GAPS = {
  type: 'object',
  properties: {
    gaps: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          class: { type: 'string' },
          file: { type: 'string' },
          logic: { type: 'string', description: 'what non-trivial behavior lives here' },
          hasTest: { type: 'boolean', description: 'whether ANY test references this class' },
        },
        required: ['class', 'file', 'logic', 'hasTest'],
      },
    },
  },
  required: ['gaps'],
}

const PROPOSALS = {
  type: 'object',
  properties: {
    proposals: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          class: { type: 'string' },
          risk: { type: 'string', description: 'high | medium | low' },
          why: { type: 'string', description: 'why untested-here is risky' },
          cases: { type: 'array', items: { type: 'string' }, description: 'the specific test cases to add' },
        },
        required: ['class', 'risk', 'why', 'cases'],
      },
    },
  },
  required: ['proposals'],
}

// Phase 1 — scan (barrier: we want the full picture before ranking).
const scanned = await parallel(
  KINDS.map(k => () =>
    agent(
      `Scan \`${root}\` for ${k.prompt}\n\nFor each class with non-trivial logic, determine whether ANY test (tests/ dir, Pest or PHPUnit) references it — grep the class name under tests/. Report every such class with hasTest=true/false. Skip trivial classes (plain getters, pure relation definitions, empty scaffolds).`,
      { label: `scan:${k.key}`, phase: 'Scan', schema: GAPS }
    )
  )
)

const untested = scanned
  .filter(Boolean)
  .flatMap(r => r.gaps)
  .filter(g => !g.hasTest)

if (untested.length === 0) {
  log('No untested classes with real logic found — coverage looks solid.')
  return { proposals: [] }
}

log(`${untested.length} untested classes found — ranking by risk`)

// Phase 2 — one ranker sees the whole set and proposes the tests worth writing.
const ranked = await agent(
  `Here are Laravel classes with real logic but no test coverage. Rank them by RISK (blast radius x likelihood of a bug hiding untested) and, for the ones worth testing, propose the specific test cases to add. Be selective — do NOT propose tests for low-value classes just to hit a number. For each proposal, list concrete cases (input -> expected outcome), not "test the happy path".\n\n` +
    `Untested classes:\n${untested.map(g => `- ${g.class} (${g.file}): ${g.logic}`).join('\n')}`,
  { label: 'rank', phase: 'Rank', schema: PROPOSALS }
)

const order = { high: 0, medium: 1, low: 2 }
const proposals = (ranked?.proposals || []).sort((a, b) => (order[a.risk] ?? 9) - (order[b.risk] ?? 9))

log(`${proposals.length} test proposals (proposal only — no tests written)`)
return { scanned: untested.length, proposals }
