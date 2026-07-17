# Example: CSS Audit — Consolidated Report

A realistic, complete output of act mode for a small `css` audit (3 groups, 14 files) on
a mid-size Laravel + Blade project. This is what lands at
`code-review/reviews/css-audit/CSS-AUDIT-CONSOLIDATED.md` after Phase 2 runs. Trimmed to
2 groups worth of findings for brevity — a real run typically has more rows per severity.

---

# CSS Audit — Consolidated Report

## Executive Summary

**Groups audited:** 3 (css-tokens, css-components, css-layout)
**Total findings:** 11 (2 critical, 6 warning, 3 suggestion)
**Overall health grade:** C+
**Top systemic issues:** Hardcoded hex colors bypass the design-token system in 6 files,
and three components duplicate the same media-query breakpoint instead of using the
`--bp-md` custom property already defined in `tokens.css`.

## Group Health Table

| Group | Grade | Critical | Warning | Suggestion | Key Issue |
|-------|-------|----------|---------|------------|-----------|
| css-tokens | A- | 0 | 1 | 1 | One legacy `!important` override |
| css-components | C | 1 | 4 | 1 | Hardcoded colors instead of tokens |
| css-layout | C+ | 1 | 1 | 1 | Duplicated breakpoint values |

## Critical Findings

### Hardcoded brand color bypasses token system

**Category:** design-token-compliance
**Affected files:**
- `resources/css/components/button.css:12`
- `resources/css/components/badge.css:8`
- `resources/css/components/alert.css:19`

**Issue:** Three component files use `color: #4F46E5` directly instead of
`var(--color-primary)`, which is already defined in `tokens.css:6` and used correctly
everywhere else. A future rebrand would miss these three files silently.

**Fix:**
```css
/* button.css:12 */
color: var(--color-primary);
```

**Systemic?** Yes — same literal hex value in 3 files, no shared origin commit. Root
cause: components copy-pasted from an older version of `button.css` before tokens were
introduced.

---

### Layout breakpoint hardcoded instead of using `--bp-md`

**Category:** design-token-compliance
**Affected files:**
- `resources/css/layout/sidebar.css:34`

**Issue:** `@media (min-width: 768px)` is hardcoded. `tokens.css` defines
`--bp-md: 768px` for exactly this purpose, and every other layout file uses
`@media (min-width: var(--bp-md))` via a PostCSS custom-media plugin already configured
in `postcss.config.js`.

**Fix:**
```css
/* sidebar.css:34 */
@media (--bp-md) {
```

**Systemic?** No — isolated to this one file.

---

## Warning Findings

### `!important` used to override a component default

**Category:** specificity
**Affected files:**
- `resources/css/tokens/overrides.css:41`

**Issue:** `.btn-danger { background: red !important; }` — a specificity war workaround
left over from a since-removed conflicting rule. No conflicting rule remains in the
current codebase, so the `!important` is now dead weight, not a fix.

**Fix:**
```css
.btn-danger { background: var(--color-danger); }
```

**Systemic?** No.

---

### Component-level color literals instead of tokens (3 more instances)

**Category:** design-token-compliance
**Affected files:**
- `resources/css/components/tooltip.css:15`
- `resources/css/components/tag.css:22`
- `resources/css/components/progress.css:9`

**Issue:** Same pattern as the Critical finding above but for secondary/neutral colors
(`#6B7280`, `#E5E7EB`) that have token equivalents (`--color-neutral-500`,
`--color-border`) but lower blast radius if left unfixed (not brand-critical colors).

**Fix:** Replace each literal with its matching token from `tokens.css:4-18`.

**Systemic?** Yes — part of the same root cause as the Critical finding.

---

## Suggestion Findings

### Inconsistent spacing scale in card padding

**Category:** consistency
**Affected files:**
- `resources/css/components/card.css:6`

**Issue:** `padding: 18px` doesn't map to the 4px spacing scale (`--space-4: 16px`,
`--space-5: 20px`) used everywhere else. Likely a manual eyeball value.

**Fix:** `padding: var(--space-5);` (closest scale value, visually near-identical).

**Systemic?** No.

## Quick Wins

| Find | Replace | Files Affected | Notes |
|------|---------|-----------------|-------|
| `#4F46E5` | `var(--color-primary)` | 3 | Safe global find/replace — verified no other meaning for this hex in the codebase |
| `#6B7280` | `var(--color-neutral-500)` | 2 | Same |
| `#E5E7EB` | `var(--color-border)` | 1 | Same |

## Systemic Patterns

### 1. Hardcoded colors bypassing the token system

**Occurrences:** 6 files
**Root cause:** Components were authored before `tokens.css` existed and never migrated.
**Fix strategy:** Run the Quick Wins find/replace table above, then add a stylelint rule
(`declaration-property-value-disallowed-list`) to block raw hex values in
`resources/css/components/` going forward — prevents regression.

## Recommendations

1. **Immediate** (this sprint): Apply the 3 Quick Wins replacements (6 files, ~15 min);
   fixes both Critical findings and 3 of the 6 Warnings.
2. **Short-term** (next sprint): Replace the hardcoded `--bp-md` breakpoint in
   `sidebar.css`; remove the dead `!important` in `overrides.css`.
3. **Ongoing**: Add a stylelint rule banning raw hex/px literals in `components/` and
   `layout/` to keep the token system from drifting again.
