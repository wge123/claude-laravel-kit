---
name: frontend-patterns
description: React and Next.js UI patterns — component composition, custom hooks, state management, and rendering performance (memoization, code splitting, virtualization). Use when building React/Next.js components, hooks, client state, or rendering performance; for forms, modals/animations, or keyboard/focus-management UI see references/forms-animation-a11y.md.
origin: ECC
---

# Frontend Development Patterns

Modern frontend patterns for React, Next.js, and performant user interfaces.

## When to Activate

- Building React components (composition, props, rendering)
- Managing state (useState, useReducer, Zustand, Context)
- Implementing data fetching (SWR, React Query, server components)
- Optimizing performance (memoization, virtualization, code splitting)
- Building forms, modals, animations, or accessible/keyboard UI (see references/forms-animation-a11y.md)

## Component Patterns

### Composition Over Inheritance

```typescript
// Good: component composition
interface CardProps {
  children: React.ReactNode
  variant?: 'default' | 'outlined'
}

export function Card({ children, variant = 'default' }: CardProps) {
  return <div className={`card card-${variant}`}>{children}</div>
}

export function CardHeader({ children }: { children: React.ReactNode }) {
  return <div className="card-header">{children}</div>
}

export function CardBody({ children }: { children: React.ReactNode }) {
  return <div className="card-body">{children}</div>
}

// Usage
<Card>
  <CardHeader>Title</CardHeader>
  <CardBody>Content</CardBody>
</Card>
```

### Compound Components

```typescript
interface TabsContextValue {
  activeTab: string
  setActiveTab: (tab: string) => void
}

const TabsContext = createContext<TabsContextValue | undefined>(undefined)

export function Tabs({ children, defaultTab }: {
  children: React.ReactNode
  defaultTab: string
}) {
  const [activeTab, setActiveTab] = useState(defaultTab)

  return (
    <TabsContext.Provider value={{ activeTab, setActiveTab }}>
      {children}
    </TabsContext.Provider>
  )
}

export function TabList({ children }: { children: React.ReactNode }) {
  return <div className="tab-list">{children}</div>
}

export function Tab({ id, children }: { id: string, children: React.ReactNode }) {
  const context = useContext(TabsContext)
  if (!context) throw new Error('Tab must be used within Tabs')

  return (
    <button
      className={context.activeTab === id ? 'active' : ''}
      onClick={() => context.setActiveTab(id)}
    >
      {children}
    </button>
  )
}

// Usage
<Tabs defaultTab="overview">
  <TabList>
    <Tab id="overview">Overview</Tab>
    <Tab id="details">Details</Tab>
  </TabList>
</Tabs>
```

### Render Props Pattern

```typescript
interface DataLoaderProps<T> {
  url: string
  children: (data: T | null, loading: boolean, error: Error | null) => React.ReactNode
}

export function DataLoader<T>({ url, children }: DataLoaderProps<T>) {
  const [data, setData] = useState<T | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<Error | null>(null)

  useEffect(() => {
    fetch(url)
      .then(res => res.json())
      .then(setData)
      .catch(setError)
      .finally(() => setLoading(false))
  }, [url])

  return <>{children(data, loading, error)}</>
}

// Usage
<DataLoader<Order[]> url="/api/orders">
  {(orders, loading, error) => {
    if (loading) return <Spinner />
    if (error) return <Error error={error} />
    return <OrderList orders={orders!} />
  }}
</DataLoader>
```

## Custom Hooks Patterns

### State Management Hook

```typescript
export function useToggle(initialValue = false): [boolean, () => void] {
  const [value, setValue] = useState(initialValue)

  const toggle = useCallback(() => {
    setValue(v => !v)
  }, [])

  return [value, toggle]
}

// Usage
const [isOpen, toggleOpen] = useToggle()
```

### Async Data Fetching Hook

```typescript
interface UseQueryOptions<T> {
  onSuccess?: (data: T) => void
  onError?: (error: Error) => void
  enabled?: boolean
}

export function useQuery<T>(
  key: string,
  fetcher: () => Promise<T>,
  options?: UseQueryOptions<T>
) {
  const [data, setData] = useState<T | null>(null)
  const [error, setError] = useState<Error | null>(null)
  const [loading, setLoading] = useState(false)

  const refetch = useCallback(async () => {
    setLoading(true)
    setError(null)

    try {
      const result = await fetcher()
      setData(result)
      options?.onSuccess?.(result)
    } catch (err) {
      const error = err as Error
      setError(error)
      options?.onError?.(error)
    } finally {
      setLoading(false)
    }
  }, [fetcher, options])

  useEffect(() => {
    if (options?.enabled !== false) {
      refetch()
    }
  }, [key, refetch, options?.enabled])

  return { data, error, loading, refetch }
}

// Usage
const { data: orders, loading, error, refetch } = useQuery(
  'orders',
  () => fetch('/api/orders').then(r => r.json()),
  {
    onSuccess: data => console.log('Fetched', data.length, 'orders'),
    onError: err => console.error('Failed:', err)
  }
)
```

### Debounce Hook

```typescript
export function useDebounce<T>(value: T, delay: number): T {
  const [debouncedValue, setDebouncedValue] = useState<T>(value)

  useEffect(() => {
    const handler = setTimeout(() => {
      setDebouncedValue(value)
    }, delay)

    return () => clearTimeout(handler)
  }, [value, delay])

  return debouncedValue
}

// Usage
const [searchQuery, setSearchQuery] = useState('')
const debouncedQuery = useDebounce(searchQuery, 500)

useEffect(() => {
  if (debouncedQuery) {
    performSearch(debouncedQuery)
  }
}, [debouncedQuery])
```

## State Management Patterns

### Context + Reducer Pattern

```typescript
interface State {
  orders: Order[]
  selectedOrder: Order | null
  loading: boolean
}

type Action =
  | { type: 'SET_ORDERS'; payload: Order[] }
  | { type: 'SELECT_ORDER'; payload: Order }
  | { type: 'SET_LOADING'; payload: boolean }

function reducer(state: State, action: Action): State {
  switch (action.type) {
    case 'SET_ORDERS':
      return { ...state, orders: action.payload }
    case 'SELECT_ORDER':
      return { ...state, selectedOrder: action.payload }
    case 'SET_LOADING':
      return { ...state, loading: action.payload }
    default:
      return state
  }
}

const OrderContext = createContext<{
  state: State
  dispatch: Dispatch<Action>
} | undefined>(undefined)

export function OrderProvider({ children }: { children: React.ReactNode }) {
  const [state, dispatch] = useReducer(reducer, {
    orders: [],
    selectedOrder: null,
    loading: false
  })

  return (
    <OrderContext.Provider value={{ state, dispatch }}>
      {children}
    </OrderContext.Provider>
  )
}

export function useOrders() {
  const context = useContext(OrderContext)
  if (!context) throw new Error('useOrders must be used within OrderProvider')
  return context
}
```

## Performance Optimization

### Memoization

```typescript
// useMemo for expensive computations
const sortedOrders = useMemo(() => {
  return orders.sort((a, b) => b.total - a.total)
}, [orders])

// useCallback for functions passed to children
const handleSearch = useCallback((query: string) => {
  setSearchQuery(query)
}, [])

// React.memo for pure components
export const OrderCard = React.memo<OrderCardProps>(({ order }) => {
  return (
    <div className="order-card">
      <h3>{order.customerName}</h3>
      <p>{order.status}</p>
    </div>
  )
})
```

### Code Splitting & Lazy Loading

```typescript
import { lazy, Suspense } from 'react'

// Lazy load heavy components
const HeavyChart = lazy(() => import('./HeavyChart'))
const ThreeJsBackground = lazy(() => import('./ThreeJsBackground'))

export function Dashboard() {
  return (
    <div>
      <Suspense fallback={<ChartSkeleton />}>
        <HeavyChart data={data} />
      </Suspense>

      <Suspense fallback={null}>
        <ThreeJsBackground />
      </Suspense>
    </div>
  )
}
```

### Virtualization for Long Lists

```typescript
import { useVirtualizer } from '@tanstack/react-virtual'

export function VirtualOrderList({ orders }: { orders: Order[] }) {
  const parentRef = useRef<HTMLDivElement>(null)

  const virtualizer = useVirtualizer({
    count: orders.length,
    getScrollElement: () => parentRef.current,
    estimateSize: () => 100,  // Estimated row height
    overscan: 5  // Extra items to render
  })

  return (
    <div ref={parentRef} style={{ height: '600px', overflow: 'auto' }}>
      <div
        style={{
          height: `${virtualizer.getTotalSize()}px`,
          position: 'relative'
        }}
      >
        {virtualizer.getVirtualItems().map(virtualRow => (
          <div
            key={virtualRow.index}
            style={{
              position: 'absolute',
              top: 0,
              left: 0,
              width: '100%',
              height: `${virtualRow.size}px`,
              transform: `translateY(${virtualRow.start}px)`
            }}
          >
            <OrderCard order={orders[virtualRow.index]} />
          </div>
        ))}
      </div>
    </div>
  )
}
```

## Forms, Animation & Accessibility

Read `references/forms-animation-a11y.md` when building forms, modals/animations, or keyboard/focus-management UI — it covers controlled form validation, error boundaries, Framer Motion list/modal animations, and keyboard navigation/focus management.

## Bundled resources

- `template.md` — fill-in skeleton for a new feature component: data fetching hook, state slot (useState vs useReducer), memoized row, virtualization/code-splitting thresholds, with a pre-ship checklist. Start here when scaffolding a feature from scratch.
- `examples/sample.md` — one complete worked example (order search panel with debounce, memoized row, lazy-loaded detail) showing the skeleton filled in, with a "why this shape" section explaining which patterns were skipped and why.
- `references/forms-animation-a11y.md` — forms, error boundaries, animation, keyboard/focus management (see above).
- `references/failure-modes-and-decisions.md` — read when a pattern above is misbehaving, or before committing to one: decision tables for composition/state/memoization/code-splitting/virtualization choices, plus failure modes (Context re-render storms, stale closures, `React.memo` defeated by inline props, lazy-load waterfalls, virtualization + find-in-page).
- `scripts/validate.sh [path]` — run against a component you just wrote (or generated from `template.md`) to catch index-as-key, `.map()` with no key, direct state mutation (`.push`/`.sort` etc.), `useEffect` with no dependency array, and stray `console.log`. Exits non-zero on any warning. Accepts a `.tsx`/`.ts`/`.jsx`/`.js` file, a directory, or a single `.md` file (it extracts fenced code blocks first, so it can check `template.md`/`examples/sample.md` directly).
