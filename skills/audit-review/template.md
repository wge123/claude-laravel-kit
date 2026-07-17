# Post-Implementation Review — {{AUDIT_TYPE}}

<!--
Fill this in and save to:
  code-review/reviews/{{AUDIT_TYPE}}-audit/post-implementation-review.md

Every {{...}} placeholder below is filled from one of the four parallel
review agents (see SKILL.md step_2_parallel_reviews). Do not add sections
beyond these — this is the fixed output contract other tooling (and
scripts/validate.sh) expects.
-->

## Post-Implementation Review

**Files changed:** {{FILE_COUNT}}
<!-- from `git diff --stat` — number of files touched -->
**Lines changed:** +{{LINES_ADDED}} / -{{LINES_REMOVED}}
<!-- from `git diff --stat` totals -->

### Redundancies
<!--
Agent 1 output. One bullet per confirmed issue, each naming the concrete
files and what should be done about it. Example shape:
- `src/a.css` and `src/b.css` both define `.card-shadow` with different
  values — consolidate into `src/tokens.css` and reference from both.

If nothing was found, the line must read exactly "None found" (not "N/A",
not left blank) — scripts/validate.sh checks for a non-empty section body.
-->
{{REDUNDANCY_FINDINGS_OR_NONE_FOUND}}

### Consistency Issues
<!--
Agent 2 output. Same bullet format as above — inconsistent patterns,
partial fixes, style drift, or missing related changes, each with file
paths and the concrete fix. "All consistent" if nothing found.
-->
{{CONSISTENCY_FINDINGS_OR_ALL_CONSISTENT}}

### Potential Regressions
<!--
Agent 3 output. CONFIRMED issues only — each bullet must show the grep/
read evidence that the removed or changed thing is (or isn't) referenced
elsewhere. Do not list hypotheticals here. "No regressions detected" if
none survive verification.
-->
{{REGRESSION_FINDINGS_OR_NONE_DETECTED}}

### Visual Comparison
<!--
Agent 4 output, only if playwright-cli was available and before-screenshots
existed. One of three states:
  - Findings: layout shifts / missing elements / broken styling, each
    naming the page and screenshot pair compared.
  - "All pages render correctly" — screenshots taken, no differences.
  - "Skipped — no playwright-cli" or "Skipped — no before-screenshots
    found" — say which, don't just omit the section.
-->
{{VISUAL_FINDINGS_OR_SKIP_REASON}}

### Verdict
<!--
Exactly one box checked. Pick using this rule of thumb (see reference.md
"Verdict decision table" for the full version):
  - Ready to commit          → all four sections above are clean
  - Minor issues             → only SUGGESTION-level or single isolated
                                findings remain, no regressions
  - Needs attention           → any CONFIRMED regression, or 2+ findings
                                that touch shared/systemic code
Leave the other two boxes unchecked with `[ ]`, don't delete them.
-->
- [ ] Ready to commit
- [ ] Minor issues — can commit after fixing {{N}} items
- [ ] Needs attention — {{N}} issues should be addressed first
