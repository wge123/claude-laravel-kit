export const meta = {
  name: 'design-judge',
  description: 'Judge panel for a design question: 3 independent approaches from different angles, scored by 3 judges, synthesized into one recommendation',
  whenToUse: 'Deciding how to build something when the solution space is wide. Required args: the design question as a string (or {question: "..."}).',
  phases: [
    { title: 'Propose', detail: '3 independent design proposals' },
    { title: 'Judge', detail: '3 judges score all proposals' },
    { title: 'Synthesize', detail: 'merge winner with best runner-up ideas' },
  ],
}

const question = typeof args === 'string' ? args : args && args.question
if (!question) return { error: 'Pass the design question as args, e.g. Workflow({name: "design-judge", args: "How should X work?"})' }

const PROPOSAL = {
  type: 'object',
  properties: {
    summary: { type: 'string' },
    design: { type: 'string' },
    tradeoffs: { type: 'string' },
  },
  required: ['summary', 'design', 'tradeoffs'],
}

const SCORES = {
  type: 'object',
  properties: {
    scores: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          proposal: { type: 'integer' },
          score: { type: 'integer', minimum: 1, maximum: 10 },
          critique: { type: 'string' },
        },
        required: ['proposal', 'score', 'critique'],
      },
    },
  },
  required: ['scores'],
}

const ANGLES = [
  { key: 'mvp-first', brief: 'Simplest thing that could work. Ruthlessly cut scope; prefer boring, proven building blocks; optimize for shipping this week.' },
  { key: 'risk-first', brief: 'Start from what can go wrong. Identify the riskiest assumptions and failure modes, and design so the risks are contained or tested first.' },
  { key: 'user-first', brief: 'Start from the user experience. Design the ideal interaction/workflow first, then work backwards to the implementation that supports it.' },
]

phase('Propose')
const proposals = (
  await parallel(
    ANGLES.map(a => () =>
      agent(
        `Design question: ${question}\n\nIf the current repo is relevant, read it first — proposals must fit the codebase that exists. Produce ONE complete design proposal from this angle: ${a.brief}\nBe concrete: components, data flow, what gets built, what explicitly does not.`,
        { label: `propose:${a.key}`, schema: PROPOSAL }
      )
    )
  )
).map((p, i) => p && { ...p, angle: ANGLES[i].key, index: i })

const live = proposals.filter(Boolean)
if (live.length === 0) return { error: 'all proposal agents failed' }

phase('Judge')
const menu = live.map(p => `Proposal ${p.index} (${p.angle}):\n${p.summary}\n${p.design}\nTrade-offs: ${p.tradeoffs}`).join('\n\n---\n\n')
const judgeVotes = (
  await parallel(
    ['practicality and cost of building it', 'correctness and long-term maintainability', 'fit for the actual problem as stated'].map(lens => () =>
      agent(
        `Design question: ${question}\n\nScore each proposal 1-10 through the lens of ${lens}. Be adversarial: name the weakest point of each.\n\n${menu}`,
        { label: `judge:${lens.split(' ')[0]}`, schema: SCORES }
      )
    )
  )
).filter(Boolean)

const totals = {}
for (const v of judgeVotes) for (const s of v.scores) totals[s.proposal] = (totals[s.proposal] || 0) + s.score
const ranked = live.map(p => ({ ...p, total: totals[p.index] || 0 })).sort((a, b) => b.total - a.total)
log(`winner: ${ranked[0].angle} (${ranked[0].total} pts)`)

phase('Synthesize')
const critiques = judgeVotes.flatMap(v => v.scores).map(s => `P${s.proposal}: ${s.critique}`).join('\n')
const synthesis = await agent(
  `Design question: ${question}\n\nWinning proposal (${ranked[0].angle}, ${ranked[0].total} pts):\n${ranked[0].design}\n\nRunner-up proposals:\n${ranked.slice(1).map(p => `(${p.angle}, ${p.total} pts) ${p.design}`).join('\n\n')}\n\nJudge critiques:\n${critiques}\n\nWrite the final recommended design: start from the winner, graft in any runner-up ideas that fix weaknesses the judges named, and address the critiques of the winner directly. End with a short build-order list.`,
  { label: 'synthesize' }
)

return { recommendation: synthesis, ranking: ranked.map(p => ({ angle: p.angle, total: p.total, summary: p.summary })) }
