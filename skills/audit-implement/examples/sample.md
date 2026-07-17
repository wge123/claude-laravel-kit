# Example: `/audit-implement css`

Context: `code-review/reviews/css-audit/` has two group reports from a prior
`/audit-global css` run — `group-css-layout.md` (3 findings) and
`group-css-forms.md` (2 findings). No group name given, so both are in scope. No
`--critical-only`/`--all` flag given, so the default filter applies (CRITICAL +
WARNING, SUGGESTION only if it's a simple search-and-replace).

`playwright-cli` is installed and `.env` has `APP_URL=http://localhost:8000`, so
before/after screenshots run.

Two agents are spawned in parallel, one per group file. Each reads its report,
applies fixes per §1 of `reference.md`, and returns a short change list. Agent for
`group-css-forms.md` skips one SUGGESTION (renaming a class used in 40+ Blade
files — not a simple search-and-replace, too risky to guess at call sites).

The final chat response, following `template.md`:

---

## Implementation Report

**Audit type:** css

**Groups processed:** 2

**Severity filter:** CRITICAL + WARNING (default), SUGGESTION only if simple search-and-replace

**Findings implemented:** 4

**Findings skipped:** 1 (ambiguous — class rename touches 40+ files)

### Files Changed

- `resources/css/layout.css` — 2 fixes applied (removed 2 dead `.legacy-grid-*` selectors, fixed z-index stacking conflict on `.modal-overlay`)
- `resources/css/forms.css` — 2 fixes applied (fixed color-contrast on `.field-error` text from 3.8:1 to 4.6:1, replaced hardcoded `#2563eb` with `var(--color-primary)`)

### Skipped Findings

- `resources/css/forms.css:88` (SUGGESTION) — rename `.frm-input` to `.form-input` for naming consistency; touches 40+ Blade templates, skipped as not a simple search-and-replace

### Screenshots

Before: `code-review/reviews/css-audit/screenshots/before-implement/`
After: `code-review/reviews/css-audit/screenshots/after-implement/`

---

Review with `git diff`, then run `/audit-review css` before committing.
