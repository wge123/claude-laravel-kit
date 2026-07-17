export const meta = {
  name: 'deep-review',
  description: 'Multi-agent review of branch/working-tree changes: dimension finders, adversarial verification, ranked confirmed findings',
  whenToUse: 'Reviewing substantial changes when a single-pass review is not thorough enough. Optional args: {base: "<git ref>"} (default origin/main).',
  phases: [
    { title: 'Scope', detail: 'collect the diff and changed files' },
    { title: 'Review', detail: 'one finder per dimension' },
    { title: 'Verify', detail: 'adversarial refuter per finding' },
  ],
}

const base = (args && args.base) || 'origin/main'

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
          title: { type: 'string' },
          detail: { type: 'string' },
          severity: { type: 'string', enum: ['critical', 'high', 'medium', 'low'] },
        },
        required: ['file', 'title', 'detail', 'severity'],
      },
    },
  },
  required: ['findings'],
}

const VERDICT = {
  type: 'object',
  properties: {
    refuted: { type: 'boolean' },
    reason: { type: 'string' },
  },
  required: ['refuted', 'reason'],
}

phase('Scope')
const scope = await agent(
  `In the current repo, summarize what changed. Run: git diff --stat ${base}...HEAD and read the full diff (git diff ${base}...HEAD). If that range is empty, fall back to uncommitted changes (git diff HEAD, plus untracked files from git status). Return the changed files with a terse per-file summary. If nothing changed at all, return {"files": []}.`,
  {
    label: 'scope',
    schema: {
      type: 'object',
      properties: {
        files: {
          type: 'array',
          items: {
            type: 'object',
            properties: { path: { type: 'string' }, summary: { type: 'string' } },
            required: ['path'],
          },
        },
        overview: { type: 'string' },
      },
      required: ['files'],
    },
  }
)
if (!scope || scope.files.length === 0) return { confirmed: [], note: 'no changes to review' }

const fileList = scope.files.map(f => `- ${f.path}: ${f.summary || ''}`).join('\n')
const DIMENSIONS = [
  { key: 'bugs', focus: 'correctness bugs: logic errors, off-by-ones, broken edge cases, wrong conditionals, race conditions' },
  { key: 'security', focus: 'security: injection, secrets in code, unsafe input handling, path traversal, authz gaps' },
  { key: 'regressions', focus: 'regressions: behavior the diff silently changes for existing callers, broken contracts, missed call sites' },
  { key: 'tests', focus: 'test coverage: changed behavior with no test, tests that assert the wrong thing, disabled or weakened tests' },
]

const results = await pipeline(
  DIMENSIONS,
  d =>
    agent(
      `You are reviewing changes in the current repo (diff base: ${base}, falling back to uncommitted changes if that range is empty).\nChanged files:\n${fileList}\n\nReview ONLY for ${d.focus}. Read the actual diff and surrounding code — do not speculate from file names. Report only findings you can anchor to a specific file and explain concretely. No style nits.`,
      { label: `review:${d.key}`, phase: 'Review', schema: FINDINGS }
    ),
  review =>
    parallel(
      ((review && review.findings) || []).map(f => () =>
        agent(
          `Adversarially verify this code-review finding in the current repo. Try hard to REFUTE it: read the file, trace the actual flow, check whether the claimed failure can really happen. Default to refuted=true if uncertain.\n\nFinding: [${f.severity}] ${f.file}${f.line ? ':' + f.line : ''} — ${f.title}\n${f.detail}`,
          { label: `verify:${f.file}`, phase: 'Verify', schema: VERDICT }
        ).then(v => ({ ...f, real: !!v && !v.refuted, verdict: v ? v.reason : 'verifier died' }))
      )
    )
)

const order = { critical: 0, high: 1, medium: 2, low: 3 }
const confirmed = results
  .filter(Boolean)
  .flat()
  .filter(Boolean)
  .filter(f => f.real)
  .sort((a, b) => order[a.severity] - order[b.severity])
log(`${confirmed.length} findings survived adversarial verification`)
return { confirmed, overview: scope.overview }
