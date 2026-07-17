# Sample output — quick weigh

Worked example for a realistic low-stakes/reversible question. This is what
a completed `template.md` (quick weigh branch) looks like filled in.

> **User asked:** "Should I use pnpm or npm for this new side project?"

---

**Mode:** quick weigh — reversible tooling decision, cheap to switch later.

**Question (reframed):** Which package manager to standardize on for a new
project, assuming no existing lockfile or team convention to preserve.

**Positions:**
- **A:** Use pnpm — faster installs, disk-efficient via content-addressable store, strict dependency resolution catches phantom-dependency bugs early.
- **B:** Use npm — zero setup (ships with Node), maximum compatibility with tutorials/CI templates/Stack Overflow answers, one less tool to explain to future contributors.
- **C:** The choice barely matters for a side project — pick whichever the project's likely eventual deployment target or a collaborator's existing tooling already assumes, since switching later costs one command (`corepack`/`ni`) either way.

**Criteria:**
- **Setup friction** — time and steps to get a contributor from clone to running, including tool installation.
- **Failure-mode quality** — how clearly the tool surfaces real dependency problems versus hiding or ignoring them.
- **Switching cost later** — effort to change package managers once the project has real dependents (CI, deploy scripts, contributors).

**Scoring:**
| Criterion | A | B | C |
|---|---|---|---|
| Setup friction | 3: requires a global install or corepack enable, one extra step for new contributors | 5: nothing to install, works the moment Node is present | 4: defers the decision, so friction is whatever A or B would have been, minus the up-front certainty |
| Failure-mode quality | 5: strict resolution surfaces phantom dependencies immediately instead of letting them ship silently | 2: permissive resolution lets undeclared transitive deps work by accident until they don't | 3: inherits whichever tool gets picked, so this criterion doesn't actually distinguish C |
| Switching cost later | 4: lockfile format differs but migration tooling exists and is low-risk pre-launch | 4: same, symmetric with A | 2: defers a decision that gets more expensive to revisit the longer the project has real dependents — this is the actual weak spot |

**Call:** Position A (pnpm), because failure-mode quality is the criterion most likely to compound — a phantom dependency caught at install time in month 1 is a five-minute fix, the same bug caught in month 8 after a contributor built on top of it is a debugging session.
**Switch-condition:** If the project needs to be maximally approachable for one-off contributors who won't touch it again (e.g. an open-source project optimizing for drive-by PRs), switch to B — setup friction dominates for that audience in a way it doesn't for a maintained side project.
**Dissent preserved:** Position B's case is that tooling homogeneity has a real, underrated value — every extra tool is one more thing a future collaborator has to already know or look up, and npm's compatibility floor is the widest available. That argument wins outright if this project is likely to onboard non-specialist contributors before it onboards specialist ones.

**Bias audit:** R6 — first-draft objection to A was "it's a bit less standard," which is weaker than B's real objection (permissive resolution hides real bugs); regenerated to state the strongest case for B instead. No other rule violations triggered.
