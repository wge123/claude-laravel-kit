# Feature Component Skeleton

A fill-in skeleton for the primary artifact this skill produces: a new
React/Next.js feature — a component that fetches data, manages local state,
renders a list efficiently, and defers its heavy parts. Copy this, replace
every `{Placeholder}` token, and **delete whichever slots the feature doesn't
need** (see comments) — an unused slot left in is speculative code, not
thoroughness.

Naming convention used below: `{Feature}` = PascalCase (e.g. `OrderSearch`),
`{item}` = camelCase singular domain noun (e.g. `order`).

```typescript
// ---------------------------------------------------------------------------
// 1. Types — one interface per shape, not one blob. Keep these next to the
//    component unless >1 component shares them.
// ---------------------------------------------------------------------------
interface {Item} {
  id: string
  // TODO: domain fields
}

interface {Feature}Props {
  // TODO: only props the *caller* must supply — no internal state here
}

// ---------------------------------------------------------------------------
// 2. Data fetching — reuse an existing project hook/SWR/React Query if one
//    exists (dependency ladder rung 2). Only hand-roll the useQuery-style
//    hook below if nothing already does this in the codebase.
// ---------------------------------------------------------------------------
function use{Feature}Data(/* TODO params */) {
  const [data, setData] = useState<{Item}[] | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<Error | null>(null)

  // TODO: fetcher — wrap in useCallback if it's a dependency of a later effect
  const refetch = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const result = await fetch('/api/TODO').then(r => r.json())
      setData(result)
    } catch (err) {
      setError(err as Error)
    } finally {
      setLoading(false)
    }
  }, [/* TODO deps */])

  useEffect(() => { refetch() }, [refetch])

  return { data, loading, error, refetch }
}

// ---------------------------------------------------------------------------
// 3. Local UI state — pick ONE, delete the other. See
//    references/failure-modes-and-decisions.md "Pattern selection" for the
//    decision table (useState vs useReducer vs Context vs a state library).
// ---------------------------------------------------------------------------
// 3a. Simple, few independent fields:
const [searchQuery, setSearchQuery] = useState('')

// 3b. Several fields that change together / have transition logic:
// type Action = { type: 'TODO'; payload: unknown }
// function {feature}Reducer(state: State, action: Action): State { /* TODO */ }
// const [state, dispatch] = useReducer({feature}Reducer, initialState)

// Debounce anything that drives a fetch or expensive filter:
const debouncedQuery = useDebounce(searchQuery, 300) // see SKILL.md "Debounce Hook"

// ---------------------------------------------------------------------------
// 4. Derived data — useMemo ONLY if the input list is large or the
//    computation is non-trivial (sort/filter over 100s of rows). A cheap
//    `.filter()` over a short array doesn't need memoizing — see
//    references/failure-modes-and-decisions.md "Memoization" for the cost/
//    benefit line.
// ---------------------------------------------------------------------------
const filtered{Item}s = useMemo(() => {
  return (data ?? []).filter(item =>
    /* TODO match against debouncedQuery */ true
  )
}, [data, debouncedQuery])

// ---------------------------------------------------------------------------
// 5. Row/child component — React.memo it once the parent re-renders on
//    every keystroke (search state) and the row itself is non-trivial to
//    render. Skip memoizing a two-line row — the comparison isn't free
//    either.
// ---------------------------------------------------------------------------
const {Item}Row = React.memo<{ item: {Item} }>(({ item }) => {
  return (
    <div className="{item}-row">
      {/* TODO */}
    </div>
  )
})

// ---------------------------------------------------------------------------
// 6. List rendering — swap in useVirtualizer (see SKILL.md "Virtualization
//    for Long Lists") once the list can realistically exceed ~100-200 rows.
//    Below that threshold, plain .map() is simpler and virtualization adds
//    complexity for no measurable win.
// ---------------------------------------------------------------------------
function {Feature}List({ items }: { items: {Item}[] }) {
  return (
    <div>
      {items.map(item => (
        <{Item}Row key={item.id} item={item} /> {/* key is the id, never index */}
      ))}
    </div>
  )
}

// ---------------------------------------------------------------------------
// 7. Heavy secondary UI (chart, modal, editor) — lazy-load, don't ship it in
//    the initial bundle. Delete this slot if the feature has no such piece.
// ---------------------------------------------------------------------------
// const {Feature}Detail = lazy(() => import('./{Feature}Detail'))

// ---------------------------------------------------------------------------
// 8. Top-level component — composition only; no business logic lives here
//    that isn't already in the hook/reducer above.
// ---------------------------------------------------------------------------
export function {Feature}({ /* TODO destructure props */ }: {Feature}Props) {
  const { data, loading, error, refetch } = use{Feature}Data()

  if (loading) return <Spinner />
  if (error) return <ErrorMessage error={error} />

  return (
    <div>
      <input
        value={searchQuery}
        onChange={e => setSearchQuery(e.target.value)}
        placeholder="Search…"
        // TODO: if this opens a listbox/dropdown, wire aria-expanded /
        // aria-activedescendant — see references/forms-animation-a11y.md
      />
      <{Feature}List items={filtered{Item}s} />
      {/* <Suspense fallback={null}><{Feature}Detail /></Suspense> */}
    </div>
  )
}
```

## Checklist before shipping

- [ ] Every list `.map()` keys on a stable id, never array index
- [ ] `useMemo`/`useCallback`/`React.memo` are only on the paths that are
      actually expensive or actually re-render on unrelated state changes —
      not applied reflexively (see "Memoization" in
      `references/failure-modes-and-decisions.md`)
- [ ] Anything driving a fetch or filter from free-typed input is debounced
- [ ] Lists that can exceed ~100-200 rows are virtualized
- [ ] Heavy/rarely-shown children (charts, modals, editors) are `lazy()` +
      `Suspense`, not imported eagerly
- [ ] Every `useEffect` has a complete, correct dependency array (no
      `// eslint-disable` to silence it — fix the dependency instead)
- [ ] Interactive controls (dropdowns, modals) have keyboard support and
      correct ARIA — see `references/forms-animation-a11y.md`
