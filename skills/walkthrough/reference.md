# Walkthrough — Reference

Deeper material that doesn't need to be reloaded every run. Read this when: you're
deciding whether walkthrough is even the right tool, Phase 0 ingest hits an
ambiguous directory, a verification claim is hard to check, a unit won't resolve
to agent-ready, or you're unsure how to score/label something in the runsheet.

## walkthrough vs. blueprint vs. light-plan vs. "just read it" — decision table

| Signal | walkthrough | blueprint | light-plan | just read it |
|---|---|---|---|---|
| A plan already exists and needs internalizing before building | Yes | — | — | — |
| Plan needs to be *created* from scratch | — | Yes (multi-PR) | Yes (single-PR) | — |
| User wants to co-read and correct a plan, not just get a summary | Yes | — | — | — |
| Goal is a deterministic runsheet a fresh agent/Workflow can execute cold | Yes | Yes (has its own execution units) | — | — |
| User just wants to know what a doc says | — | — | — | Yes |
| Plan is a multi-file blueprint dir that's never been read together | Yes | — | — | — |

If the user hands you a doc and says "walk me through this" but no plan exists yet,
that's blueprint/light-plan territory — redirect rather than forcing an ingest of
nothing.

## Phase 0 — spine detection, in full

For a directory input, try in this order and stop at the first hit:

1. `README.md`, `ROADMAP.md`, `BRIEF.md`, `index.md` (case-insensitive) at the
   directory root.
2. Numeric ordering: `00-*`, `01-*`, `phase-1-*`, `step-1-*` — read the lowest
   number first as the spine if no named spine file exists; the rest are parts.
3. If two candidates tie (e.g. both `README.md` and `00-overview.md` exist),
   prefer the named file (`README.md`) — numeric files are usually parts, not spines,
   unless the named file is a stub (<10 lines) that just points at the numeric series.
4. No candidate at all: list every `.md` file in the directory (not recursively)
   and ask the user which one is the spine, batched into one AskUserQuestion.

Once the spine is found, read it fully before touching any part file — the spine
usually states dependency order between parts, which changes your read order.

## Verification techniques cheat-sheet

Phase 1 step 2 says "check the claims that are checkable now." Concretely:

| Claim type | How to check |
|---|---|
| "File X exists / was added in step N" | `ls`/`Read` the path; don't trust a stale directory listing from earlier in the session |
| "Function/class `foo` does X" | Grep for the definition, read it — a plan describing behavior from memory is exactly what drifts |
| "This flag/env var is named X" | Grep the config/env-schema file, not just usage sites — usage may be stale too |
| "We currently do X" (current-state claim) | `git log --oneline -- <path>` for recent history, then read the current file — plans are often written against an earlier commit |
| "Line N says X" | Open the file at that line — line numbers shift; if wrong, note both the plan's claim and the actual line in the ledger |
| A cross-reference to another part of a multi-file blueprint | Confirm the referenced file/section still exists under that name — parts get renamed independently of the spine |

Evidence format for the ✅/⚠️/❌ marks: cite what you checked, not just the verdict —
`⚠️ drifted — plan cites src/auth.ts:40, function moved to src/auth/session.ts:12`
is checkable by the user in one glance; `⚠️ drifted` alone is not.

## Divergence ledger resolution taxonomy

Every ledger row and every Decisions-needed row resolves to one of four states —
use these words exactly, the runsheet and any tooling reading it depend on them:

- **decided** — a genuine open question, resolved live with the user during the
  walkthrough (via AskUserQuestion or plain confirmation). Record the choice and
  the one-clause why.
- **corrected** — the plan was factually wrong (stale reference, contradicted
  itself, described removed behavior) and you fixed the claim, not a preference.
  No user decision was needed, just ground-truth.
- **deferred** — cannot be decided now. Requires a concrete unblock trigger
  ("after 2 weeks of M1 usage data", "once the vendor contract is signed", "after
  D2 is resolved") in the Status/resolution text. "later" or "TBD" is not a
  trigger and should be pushed back on — ask what would actually need to be true.
- **open** — surfaced but genuinely not yet triaged into one of the above
  (transient state only; every item should leave Phase 3 as one of the other three).

## agent-ready: no — reason taxonomy

When a unit can't be marked `agent-ready: yes`, name the blocker with one of these:

| Blocker | Meaning | Example |
|---|---|---|
| `decision` | Gated on a human choice not yet made | Which Redis client to use (see D1 in examples/sample-runsheet.md) |
| `physical` | Real-world action | Rack a server, sign a physical document |
| `auth` | Login/payment/credential an agent must not hold or use unattended | Cloud console access, production DB credentials |
| `tooling` | Agent could do it if a tool/integration existed | No API/CLI exists yet for the target system |
| `social` | Involves another person's action or approval | Needs sign-off from another team, a PR review from a specific person |
| `policy` | User wants this step human-only regardless of feasibility | User doesn't want an agent touching billing config, even read-only |

Reference this word in the unit's `agent-ready: no —` text so a scan of the
runsheet tells you the automation backlog shape at a glance (several `tooling`
blockers clustering on the same missing capability is a signal to go build it).

## size (S/M/L) — rough thresholds

Not a strict LOC count — a feel for how much a fresh agent needs to hold in
its head to execute the unit correctly:

- **S** — one file, one clear change, accept check is a single command. Minutes,
  not an investigation.
- **M** — a few files in one subsystem, or one file with a non-trivial algorithm.
  Might need to read a neighboring file to get conventions right.
- **L** — cross-cutting (touches multiple subsystems, or a migration/infra
  change with a blast radius). If a unit keeps feeling bigger than L as you
  write it, that's a sign it should be split into two units with an explicit
  `depends` edge between them rather than left as one oversized L.

## parallel-group notation

- Units with no dependency on each other and no shared file get the same letter
  (`A`, `B`, ...) — they're safe to hand to concurrent agents/Workflow branches.
- A unit that must run alone relative to everything before/after it (e.g. a
  migration, an infra provisioning step) gets `serial`, not a lettered group.
- Two units in the same group must not touch the same file — if they do, either
  split the file-level work or make one depend on the other and separate the
  groups.
- The critical path (Phase 2, "note the critical path") is the longest
  `depends`-chain across groups — call it out in one line under the Units list
  when it's non-obvious, e.g. "critical path: S01 -> S03 -> S04".

## Edge cases

| Situation | What to do |
|---|---|
| Plan is already deterministic (rare) | Say so; skip Phase 2 rewriting; emit the runsheet as a thin index over the plan's own steps (per SKILL.md Style constraints) rather than manufacturing units that duplicate it |
| Directory has no spine and no numeric ordering | Ask the user which file is the spine (batched AskUserQuestion) — don't guess by file size or mtime |
| Plan references a file/function that no longer exists anywhere in the repo | Mark ❌ wrong with evidence (e.g. `git log --all --oneline -- <path>` shows it was deleted); this is a `corrected` ledger row, and any unit depending on it becomes `BLOCKED` until the plan's replacement approach is decided |
| Plan is very long (20+ sections) | Offer the batch-the-rest pacing option from Phase 1 after ~3 chunks; don't silently push through — the point is shared understanding, which degrades if the user disengages |
| Two sections of the plan genuinely contradict each other and neither is stale | This is a `decided` ledger row, not `corrected` — put it to the user as a live decision, don't silently pick one reading |
| A unit's acceptance check would require infrastructure that doesn't exist yet (e.g. a staging environment) | The check can still be stated hypothetically ("once staging Redis exists, `redis-cli -u $REDIS_URL PING` returns PONG") — state it and mark `agent-ready: no — tooling` or `auth`, don't leave `accept` blank |
| Blueprint parts disagree on order (spine says A-then-B, a part file implies B-then-A) | Ledger row, `decided` after confirming with the user which is authoritative — usually the spine wins, but say so explicitly rather than assuming |

## Vague step red flags

Phrases that mean a `do` field isn't concrete enough yet — if you catch yourself
writing one, either narrow it by reading the code, or demote the unit to
`BLOCKED(D<n>)`:

"update as needed", "handle edge cases", "improve X", "clean up Y", "make sure
X works", "refactor as appropriate", "add proper error handling" (name the
specific error paths instead), "wire it up" (name the exact call sites).
