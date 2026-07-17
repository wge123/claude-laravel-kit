# Workflow script template

Fill-in skeleton for a dynamic workflow script. Copy, replace the `<...>` slots, delete the
patterns you don't need. The body is plain JavaScript (NOT TypeScript) with top-level `await`.

```js
// meta MUST be a pure literal — no variables, spreads, template strings, or function calls.
export const meta = {
  name: '<kebab-case-name>',                    // becomes /<name> when saved
  description: '<one line — shown in the permission dialog>',
  // Optional: shown in the workflow list when saved
  // whenToUse: '<when a future session should reach for this>',
  phases: [
    // One entry per phase() call / per opts.phase string. Titles matched EXACTLY.
    { title: '<Phase 1>', detail: '<what happens here>' },
    { title: '<Phase 2>', detail: '<what happens here>' },
  ],
}

// ---- Structured-output schemas (JSON Schema). agent() returns the validated object. ----
const RESULT = {
  type: 'object',
  properties: {
    // <fields the executor must report>
    item: { type: 'string' },
    findings: { type: 'array', items: { type: 'string' } },
  },
  required: ['item', 'findings'],
}

const VERDICT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'string' } },
  },
  required: ['pass', 'issues'],
}

// ---- Work-list. GOTCHA: args can arrive undefined even when passed as a JSON array. ----
// Hardcode the default list and treat args as an override:
const DEFAULT_ITEMS = ['<item-1>', '<item-2>']
const items = Array.isArray(args) ? args
  : (typeof args === 'string' && args.length ? JSON.parse(args) : DEFAULT_ITEMS)

// ---- Prompt builders. Prompts must be SELF-CONTAINED: absolute paths, full rubric, ----
// ---- output contract. The subagent has none of your conversation context.          ----
function workPrompt(item, feedback) {
  return `<role and task for one item: what to read, what to do, quality bar, constraints.
Absolute paths. Say "your final message is data for the coordinating script, not prose".>
Item: ${item}
${feedback ? `A previous verification FAILED with these issues — address every one:\n${feedback}` : ''}
Return via StructuredOutput: <field meanings>.`
}

function verifyPrompt(item, res) {
  return `Adversarially verify the work on "${item}". The executor claims:
${JSON.stringify(res)}
Check on disk / against sources. Challenge weak claims. Return pass=true only if ALL checks hold;
otherwise pass=false with concrete, actionable issues.`
}

// ---- PATTERN A: fill → verify → retry-with-feedback (proven shape; delete if unused) ----
let pending = items.map(name => ({ name, feedback: '' }))
const done = []
let round = 0
while (pending.length && round < 3) {
  round++
  log(`Round ${round}: ${pending.length} items`)
  const results = await pipeline(
    pending,
    (item, orig) => agent(workPrompt(orig.name, orig.feedback),
      { label: `work:${orig.name}`, phase: '<Phase 1>', schema: RESULT }),
    (res, orig) => agent(verifyPrompt(orig.name, res),
      { label: `verify:${orig.name}`, phase: '<Phase 2>', schema: VERDICT }).then(v => ({ res, v })),
  )
  const next = []
  results.forEach((r, i) => {                    // index-map back: null = agent died/dropped
    const orig = pending[i]
    if (r && r.v && r.v.pass) done.push({ item: orig.name, ...r.res })
    else next.push({ name: orig.name, feedback: r && r.v ? r.v.issues.join('; ') : 'agent failed — redo' })
  })
  pending = next
  log(`Round ${round} done: ${done.length} passed, ${pending.length} to retry`)
}
return { passed: done, unresolved: pending.map(p => p.name) }

// ---- PATTERN B: barrier + dedup + verify (use ONLY when a stage needs ALL results) ----
// const all = await parallel(items.map(it => () => agent(workPrompt(it), {schema: RESULT})))
// const deduped = dedupe(all.filter(Boolean))   // cross-item work justifies the barrier
// const verified = await parallel(deduped.map(f => () => agent(verifyPrompt(f.item, f), {schema: VERDICT})))

// ---- PATTERN C: loop-until-dry (unknown-size discovery; stop after 2 empty rounds) ----
// const seen = new Set(); let dry = 0
// while (dry < 2) {
//   const found = (await parallel(LENSES.map(l => () => agent(l.prompt, {schema: RESULT}))))
//     .filter(Boolean).flatMap(r => r.findings)
//   const fresh = found.filter(f => !seen.has(f))
//   if (!fresh.length) { dry++; continue }
//   dry = 0; fresh.forEach(f => seen.add(f))
// }
```

## Slot-filling checklist

- [ ] `meta.name` kebab-case; `meta.phases` titles exactly match every `phase()` / `opts.phase` string
- [ ] Schemas cover everything the coordinating script needs — never parse prose results
- [ ] Prompts self-contained (absolute paths, rubric, output contract, "no prose" note)
- [ ] Work-list hardcoded with `args` as override, never `args` alone
- [ ] `pipeline()` by default; a barrier only where a stage genuinely needs ALL prior results
- [ ] Failed/null agents handled (`.filter(Boolean)` or index-mapped retry)
- [ ] No `Date.now()` / `Math.random()` / argless `new Date()` (they throw — breaks resume)
- [ ] Retry loop bounded (e.g. `round < 3`) and `unresolved` reported, never silently dropped
- [ ] `return` value is small structured data — the conversation only sees this
