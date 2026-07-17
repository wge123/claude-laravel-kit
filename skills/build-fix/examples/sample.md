# Worked Example

Context: a Next.js + TypeScript repo. The user just ran `npm run build` after
merging a large PR and it failed. `build-fix` auto-triggers, detects the
build system from `package.json`'s `build` script (Step 1), runs it, and
parses 4 errors across 3 files (Step 2). It fixes three one at a time,
re-verifying after each (Step 3), and stops on the fourth per the
"architectural change" guardrail (Step 4). Below is the Step 5 summary it
posts in chat, following `template.md`.

---

# Build Fix Summary

**Build system:** npm (`next build`, which runs `tsc --noEmit` internally)
**Build command:** `npm run build`
**Started with:** 4 errors across 3 files

## Fixed (3)

- `src/lib/pricing.ts:18` — `discount` was typed `number` but callers pass `number | undefined` from an optional query param → widened the parameter type to `number | undefined` and added a `?? 0` default at the one call site that assumed a number
- `src/components/CartSummary.tsx:54` — missing import for `formatCurrency` after it was moved to `src/lib/format.ts` in the same PR → updated the import path
- `src/app/api/checkout/route.ts:31` — `Response.json()` called with a third argument that doesn't exist in this Next.js version's type defs → removed the extra argument, moved the status code into the options object where the type expects it

## Remaining (1)

- `src/lib/inventory.ts:102` — `reserveStock(items: CartItem[])` is called with `items: CartItem[] | null` from `src/app/api/checkout/route.ts:22`, and the null case is only possible because `getCart()` can return `null` for an expired session — fixing this locally (e.g. `items!`) would silently mask expired-session bugs; needs a decision on how checkout should handle an expired cart (redirect vs. error vs. re-create), which is a product/architecture call, not a type fix

## New errors introduced

None.

## Next steps

- Decide how checkout should behave when `getCart()` returns `null` (expired session) — redirect to `/cart`, throw a user-facing error, or re-create an empty cart — then update `reserveStock`'s call site accordingly
- Once that's decided, re-run `npm run build` to confirm the last error clears
