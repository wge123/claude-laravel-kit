export const meta = {
  name: 'bug-hunt',
  description: 'Loop-until-dry bug hunt over a codebase: diverse finder lenses, 3-lens majority judging, stops after 2 empty rounds',
  whenToUse: 'Finding real bugs in a repo or subsystem. Optional args: {target: "<path or subsystem description>"} to narrow scope. Respects a "+Nk" token budget if set.',
  phases: [
    { title: 'Find', detail: 'parallel finders, one lens each' },
    { title: 'Judge', detail: '3-lens majority vote per fresh bug' },
  ],
}

const target = (args && args.target) || 'the whole repository'

const BUGS = {
  type: 'object',
  properties: {
    bugs: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          file: { type: 'string' },
          line: { type: 'integer' },
          desc: { type: 'string' },
          failure: { type: 'string' },
        },
        required: ['file', 'desc', 'failure'],
      },
    },
  },
  required: ['bugs'],
}

const VERDICT = {
  type: 'object',
  properties: { real: { type: 'boolean' }, reason: { type: 'string' } },
  required: ['real', 'reason'],
}

const FINDERS = [
  { key: 'edge-cases', prompt: 'boundary conditions: empty inputs, off-by-one, null/undefined, unicode, huge inputs' },
  { key: 'error-paths', prompt: 'error handling: swallowed errors, missing cleanup on failure, partial writes, wrong fallbacks' },
  { key: 'state', prompt: 'state and concurrency: stale caches, race conditions, ordering assumptions, shared mutable state' },
  { key: 'contracts', prompt: 'API contracts: callers passing shapes the callee does not handle, silent type coercion, mismatched assumptions between modules' },
]

const key = b => `${b.file}:${b.desc.slice(0, 60)}`
const seen = new Set()
const confirmed = []
let dry = 0
let round = 0

while (dry < 2 && round < 4) {
  if (budget.total && budget.remaining() < 60000) {
    log(`stopping: token budget nearly spent (${Math.round(budget.remaining() / 1000)}k left)`)
    break
  }
  round++
  const found = (
    await parallel(
      FINDERS.map(f => () =>
        agent(
          `Hunt for REAL bugs in ${target} in the current repo. Round ${round}. Focus lens: ${f.prompt}. Read actual code, trace actual flows. Only report bugs with a concrete failure scenario (inputs/state -> wrong result). Do not report style issues or hypotheticals you cannot anchor in code.${seen.size ? `\n\nAlready found (do NOT re-report): ${[...seen].join('; ')}` : ''}`,
          { label: `find:${f.key}:r${round}`, phase: 'Find', schema: BUGS }
        )
      )
    )
  )
    .filter(Boolean)
    .flatMap(r => r.bugs)

  const fresh = found.filter(b => !seen.has(key(b)))
  if (fresh.length === 0) {
    dry++
    log(`round ${round}: nothing new (${dry}/2 dry rounds)`)
    continue
  }
  dry = 0
  fresh.forEach(b => seen.add(key(b)))

  const judged = await parallel(
    fresh.map(b => () =>
      parallel(
        ['correctness (is the logic actually wrong?)', 'reachability (can this code path really execute with these inputs?)', 'impact (does the failure matter, or is it harmless?)'].map(lens => () =>
          agent(
            `Judge this bug report via the ${lens} lens. Read the code yourself. Answer real=false unless the bug survives your lens.\n\nBug: ${b.file}${b.line ? ':' + b.line : ''} — ${b.desc}\nClaimed failure: ${b.failure}`,
            { phase: 'Judge', label: `judge:${b.file}`, schema: VERDICT }
          )
        )
      ).then(vs => ({ b, votes: vs.filter(Boolean).filter(v => v.real).length }))
    )
  )
  const kept = judged.filter(Boolean).filter(j => j.votes >= 2)
  confirmed.push(...kept.map(j => j.b))
  log(`round ${round}: ${fresh.length} candidates, ${kept.length} confirmed (total ${confirmed.length})`)
}

return { confirmed, rounds: round }
