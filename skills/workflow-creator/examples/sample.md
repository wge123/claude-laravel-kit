# Example output: a complete authored workflow

What the skill produces for the request *"make a workflow that checks every markdown doc in
docs/ for broken relative links and fixes them"*. Note the shape: scouted work-list hardcoded,
fill→verify→retry pattern, schemas instead of prose parsing, bounded rounds, small return value.

```js
export const meta = {
  name: 'fix-doc-links',
  description: 'Find and fix broken relative links across docs/, verifying each fix',
  whenToUse: 'After moving/renaming files under docs/, or when link rot is suspected.',
  phases: [
    { title: 'Fix', detail: 'one agent per doc repairs broken relative links' },
    { title: 'Verify', detail: 'independent agent re-checks every link in the changed doc' },
  ],
}

const RESULT = {
  type: 'object',
  properties: {
    file: { type: 'string' },
    fixed: { type: 'array', items: { type: 'string' }, description: 'old -> new per repaired link' },
    unfixable: { type: 'array', items: { type: 'string' }, description: 'links with no resolvable target' },
  },
  required: ['file', 'fixed', 'unfixable'],
}

const VERDICT = {
  type: 'object',
  properties: { pass: { type: 'boolean' }, issues: { type: 'array', items: { type: 'string' } } },
  required: ['pass', 'issues'],
}

// Work-list scouted inline before authoring (ls docs/**/*.md), hardcoded; args overrides.
const DOCS = ['docs/setup.md', 'docs/api/auth.md', 'docs/api/errors.md', 'docs/deploy.md']
const files = Array.isArray(args) ? args : DOCS

function fixPrompt(f, feedback) {
  return `Repair broken RELATIVE links in /repo/${f}. Read the file, resolve each relative link
against the repo tree (test -f / Glob), and fix targets that moved — match by filename first,
then by heading text. Do not touch external URLs or anchors that resolve. Leave genuinely
dead links unchanged and report them as unfixable instead of guessing.
${feedback ? `Previous verification failed — address every issue:\n${feedback}` : ''}
Your final message is data for the coordinating script. Return via StructuredOutput.`
}

function verifyPrompt(f, res) {
  return `Adversarially verify link repairs in /repo/${f}. The fixer claims: ${JSON.stringify(res)}
Re-resolve EVERY relative link in the file on disk (not just the claimed fixes). pass=false with
concrete issues if any relative link is still broken, any "fix" points at a wrong-but-existing
file, or a claimed unfixable link actually has an obvious target.`
}

let pending = files.map(name => ({ name, feedback: '' }))
const done = []
let round = 0
while (pending.length && round < 3) {
  round++
  log(`Round ${round}: ${pending.length} docs`)
  const results = await pipeline(
    pending,
    (item, orig) => agent(fixPrompt(orig.name, orig.feedback),
      { label: `fix:${orig.name}`, phase: 'Fix', schema: RESULT }),
    (res, orig) => agent(verifyPrompt(orig.name, res),
      { label: `verify:${orig.name}`, phase: 'Verify', schema: VERDICT }).then(v => ({ res, v })),
  )
  const next = []
  results.forEach((r, i) => {
    const orig = pending[i]
    if (r && r.v && r.v.pass) done.push(r.res)
    else next.push({ name: orig.name, feedback: r && r.v ? r.v.issues.join('; ') : 'agent failed — redo' })
  })
  pending = next
}
return {
  repaired: done,
  unresolved: pending.map(p => p.name),
  deadLinks: done.flatMap(d => d.unfixable.map(u => `${d.file}: ${u}`)),
}
```

Alongside the script, the skill's answer to the user includes:

> **Scale estimate:** 4 docs × 2 agents + retries ≈ 8–12 agents. Well under the Large-workflow
> threshold. Launching now; watch with `/workflows`. If this run does what you want, save it
> with `s` in /workflows (or I can write it to `.claude/workflows/fix-doc-links.js`) — future
> runs take a file list via args: `/fix-doc-links ["docs/new.md"]`.
