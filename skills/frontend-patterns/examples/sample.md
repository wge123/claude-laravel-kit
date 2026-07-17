# Worked Example: Order Search Panel

A complete, realistic instance of the skeleton from `template.md` — a
debounced search over an order list, a memoized row, and a lazy-loaded
detail panel. Trimmed to what a real PR would contain: no speculative props,
no unused layers.

```typescript
// components/OrderSearchPanel.tsx
import React, { lazy, Suspense, useCallback, useEffect, useMemo, useState } from 'react'

interface Order {
  id: string
  customerName: string
  status: 'pending' | 'shipped' | 'delivered'
  total: number
}

// Heavy detail view (charts + timeline) — not needed until a row is clicked.
const OrderDetail = lazy(() => import('./OrderDetail'))

function useDebounce<T>(value: T, delay: number): T {
  const [debounced, setDebounced] = useState(value)
  useEffect(() => {
    const handle = setTimeout(() => setDebounced(value), delay)
    return () => clearTimeout(handle)
  }, [value, delay])
  return debounced
}

function useOrders() {
  const [orders, setOrders] = useState<Order[] | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<Error | null>(null)

  useEffect(() => {
    let ignore = false
    setLoading(true)
    fetch('/api/orders')
      .then(res => res.json())
      .then(data => { if (!ignore) setOrders(data) })
      .catch(err => { if (!ignore) setError(err) })
      .finally(() => { if (!ignore) setLoading(false) })
    return () => { ignore = true } // avoid setState after unmount / stale overwrite
  }, [])

  return { orders, loading, error }
}

// Non-trivial render (status badge, currency formatting) and the parent
// re-renders on every keystroke — worth memoizing.
const OrderRow = React.memo<{ order: Order; onSelect: (id: string) => void }>(
  ({ order, onSelect }) => (
    <button className="order-row" onClick={() => onSelect(order.id)}>
      <span>{order.customerName}</span>
      <span className={`status status-${order.status}`}>{order.status}</span>
      <span>${(order.total / 100).toFixed(2)}</span>
    </button>
  )
)

export function OrderSearchPanel() {
  const { orders, loading, error } = useOrders()
  const [query, setQuery] = useState('')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const debouncedQuery = useDebounce(query, 300)

  // onSelect is a dependency of the memoized OrderRow's onClick — stable
  // reference keeps the memo comparison meaningful.
  const handleSelect = useCallback((id: string) => setSelectedId(id), [])

  // Cheap filter over a bounded list (orders page, not a full export) — no
  // useVirtualizer here; this stays plain .map() below ~200 rows.
  const filteredOrders = useMemo(() => {
    if (!orders) return []
    const q = debouncedQuery.trim().toLowerCase()
    if (!q) return orders
    return orders.filter(o => o.customerName.toLowerCase().includes(q))
  }, [orders, debouncedQuery])

  if (loading) return <Spinner />
  if (error) return <ErrorMessage error={error} />

  return (
    <div className="order-search-panel">
      <input
        value={query}
        onChange={e => setQuery(e.target.value)}
        placeholder="Search by customer name…"
        aria-label="Search orders"
      />

      <div role="list">
        {filteredOrders.map(order => (
          <OrderRow key={order.id} order={order} onSelect={handleSelect} />
        ))}
      </div>

      {selectedId && (
        <Suspense fallback={<div className="detail-skeleton" />}>
          <OrderDetail orderId={selectedId} onClose={() => setSelectedId(null)} />
        </Suspense>
      )}
    </div>
  )
}
```

## Why this shape

- **`useOrders`** is a one-off hook, not the generic `useQuery` from
  SKILL.md — this screen has exactly one call site, so a configurable
  `key`/`fetcher`/`options` API would be speculative (dependency ladder rung
  1). The `ignore` flag guards against a stale response landing after
  unmount, which SKILL.md's simpler `useQuery` example skips for brevity.
- **`OrderRow` is memoized, `OrderDetail` is lazy** — two different
  performance problems, two different fixes. The row re-renders on every
  keystroke (search state lives in the parent) so it needs `React.memo` +
  a stable `onSelect`; the detail panel is heavy but rarely shown, so it's
  split out of the bundle instead.
- **No `useReducer`, no Context, no virtualization** — three fields
  (`orders`, `query`, `selectedId`) that don't change together, one
  component tree deep, one bounded list. Reaching for any of those here
  would be solving a problem this screen doesn't have (see
  `references/failure-modes-and-decisions.md` "Pattern selection").
- **`Suspense fallback` reserves visual space** (`.detail-skeleton`) rather
  than rendering `null`, so mounting `OrderDetail` doesn't cause a layout
  shift.
