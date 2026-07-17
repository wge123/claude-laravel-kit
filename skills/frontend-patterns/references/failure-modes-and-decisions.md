# Failure Modes & Pattern Selection

Depth that doesn't fit in SKILL.md's worked examples: when to reach for each
component/state/performance pattern versus skip it, and how each one actually
breaks in production. Read this when a pattern from SKILL.md is misbehaving,
or before committing to one for a new feature. For forms, animation, and
keyboard/focus-management specifics, see `forms-animation-a11y.md` instead.

## Pattern selection

### Component composition

| Situation | Use | Skip |
|---|---|---|
| Parent just needs to arrange children (layout, wrapper) | Composition (`children` prop) | Compound components — no shared state to coordinate |
| Sibling parts need shared implicit state (active tab, open item) without prop drilling | Compound components (Context internally) | Plain composition — it can't share state between siblings |
| Caller needs to control *how* something renders per-item, not just *what* | Render props / children-as-function | Compound components — overkill for a single render slot |
| A component's only job is fetching+branching (loading/error/data) and callers rarely need custom render logic | A hook (`useQuery`-style) returning `{ data, loading, error }`, JSX stays in the caller | Render props — the indirection buys nothing if there's one caller |

**Failure modes:**
- Compound components thrown outside their Provider fail at runtime, not
  compile time — the `if (!context) throw` guard in SKILL.md's `Tabs` example
  is not optional boilerplate, it's the only thing turning a silent `undefined`
  bug into a debuggable error at the call site that broke it.
- Render-props components that create a new inline function per render
  (`children={(data) => ...}` written inline in JSX) defeat `React.memo` on
  the component itself — the prop is a new reference every render. Fine for a
  cheap component; a real cost once that component is itself expensive.

### State management

| Situation | Use | Skip |
|---|---|---|
| A few independent primitives (open/closed, input text) | `useState`, one call per concern | `useReducer` — adds indirection for state that never changes together |
| Several fields change together, or the "next state" depends on the action more than the current value | `useReducer` | Multiple `useState` calls — you'll end up reconstructing the transition logic ad hoc at every call site |
| State is read by 2+ components more than 2 levels apart, changes infrequently (auth user, theme, feature flags) | Context (+ `useReducer` if the shape is complex) | Prop drilling past 2-3 levels, but also skip Context for state that changes on every keystroke |
| State changes frequently (search input, drag position, list filters) AND many components read it | External store (Zustand/Jotai) — selective subscriptions avoid the re-render storm below | Context — see failure mode below |
| State belongs to the URL (filters, pagination, selected tab that should survive refresh/back-button) | URL search params | Any client state — it'll desync from the URL on refresh/share |

**Failure modes:**
- **Context re-render storm**: every component calling `useContext(X)`
  re-renders on *any* change to the provided value, even fields that
  component doesn't read. A single `{ state, dispatch }` object from
  `useReducer` (as in SKILL.md's `OrderContext`) means one keystroke in
  `selectedOrder` re-renders every consumer of `orders` too. Split into
  multiple Contexts by update frequency, or move fast-changing state to a
  store with selectors, once this is measurably slow.
- **Stale closures**: a `useCallback`/`useEffect` that reads state without
  listing it as a dependency captures the value from the render it was
  created in. Classic symptom: a debounced search handler that always "sees"
  the first-typed query. Fix is either the correct dependency array or the
  functional updater form (`setState(prev => ...)`), not adding a ref to
  dodge the lint rule.
- **`useReducer` action explosion**: a reducer with 15+ action types
  handling unrelated concerns is usually 2+ reducers glued together (mirrors
  the "god repository" smell in backend-patterns) — split by the state slice
  that actually changes together.

### Memoization

| Situation | Use | Skip |
|---|---|---|
| Sort/filter/transform over a large (100s+) or non-trivially-computed array, every render | `useMemo` | A `.filter()` over a handful of items — the memo overhead (comparison + cache) can exceed the work it saves |
| Function passed to a `React.memo`-wrapped child, or a `useEffect` dependency | `useCallback` | A function only used inline in JSX event handlers with no memoized child underneath — wrapping it buys nothing |
| A component re-renders often (parent state changes) but its own output rarely changes for the same props | `React.memo` | A component that receives new object/array/function props every render anyway — memo compares references, so it never bails out and just adds a comparison cost |

**Failure modes:**
- The single most common way `React.memo` "doesn't work": the parent passes
  an inline object, array, or arrow function as a prop (`style={{...}}`,
  `options={[...]}`, `onClick={() => ...}`). That's a new reference every
  render, so the memo comparison always fails. Fix at the source — hoist the
  literal, or wrap the callback in `useCallback` — not by adding a custom
  `areEqual` deep-compare (that's usually slower than just re-rendering).
- Reflexive memoization (wrapping every value in `useMemo`/`useCallback` "to
  be safe") adds a dependency-array bug surface and a comparison cost for
  cases that were never slow. Profile first (React DevTools Profiler), then
  memoize the component that actually shows up.

### Code splitting

| Situation | Use | Skip |
|---|---|---|
| Component is heavy (charting lib, rich text editor, 3D) and not needed on initial paint | `lazy()` + `Suspense` | Small/cheap components — the extra network round trip and loading-state complexity isn't worth it |
| Component is behind a route the user may never visit | Route-level code splitting (framework-provided, e.g. Next.js automatic per-route) | Manual `lazy()` at the leaf — the framework already splits at the route boundary |

**Failure modes:**
- Chaining `lazy()` imports serially (component A lazy-loads and, once
  mounted, *its* child B also lazy-loads) creates a request waterfall — each
  chunk only starts downloading after the previous one resolves and renders.
  If B is known to be needed whenever A is, either bundle them together or
  prefetch B while A is loading (`import()` the module without waiting on
  it, ahead of the `Suspense` boundary).
- A `Suspense fallback={null}` around a component that shifts layout once it
  loads causes cumulative layout shift (CLS) — reserve the space (fixed
  height/skeleton) instead of collapsing it to nothing while pending.

### Virtualization

| Situation | Use | Skip |
|---|---|---|
| List can realistically exceed ~100-200 rendered rows (tables, feeds, chat) | `useVirtualizer` (SKILL.md "Virtualization for Long Lists") | Short/bounded lists — virtualization adds scroll-container constraints (fixed height, `overflow: auto`) and breaks plain-CSS layout tricks (e.g. `Ctrl+F` in-page search, print stylesheets) for no benefit below that size |

**Failure modes:**
- Virtualized lists render rows `position: absolute` inside a sized
  container — anything relying on natural document flow (browser
  find-in-page, screen-reader "read whole page" flows, print) only sees the
  currently-mounted rows. If those use cases matter for this list, don't
  virtualize, or ship a non-virtualized print/export view alongside it.
- `estimateSize` that's wildly wrong for variable-height rows causes visible
  jump/scroll-position drift as real measurements replace the estimate.
  Measure a representative row (or use the library's dynamic-measurement
  mode) rather than guessing a constant.

## Hooks

- **Debounce hook race**: `useDebounce` in SKILL.md updates state after
  `delay`, but if the *consuming* effect's own cleanup doesn't cancel an
  in-flight fetch, a fast typist can have an earlier (now-stale) response
  arrive after a later one and overwrite it. Guard with an `AbortController`
  in the fetch effect, or an `ignore` flag set in the cleanup function.
- **`useEffect` with a fetch and no cleanup** leaks: the promise resolves
  after unmount and calls `setState` on an unmounted component. Track an
  `ignore`/`cancelled` flag (or `AbortController`) and check it before every
  `setState` inside the effect.
