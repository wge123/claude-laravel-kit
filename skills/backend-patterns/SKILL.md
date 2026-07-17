---
name: backend-patterns
description: Server-side implementation patterns for Node.js, Express, and Next.js API routes — repository/service layers, middleware, database query optimization (N+1, transactions), auth, and rate limiting. Use when structuring server-side code, services/repositories, database access, queues, caching, or API implementations.
origin: ECC
---

# Backend Development Patterns

Backend architecture patterns and best practices for scalable server-side applications.

## When to Activate

- Implementing repository, service, or controller layers
- Optimizing database queries (N+1, indexing, connection pooling, transactions)
- Structuring error handling and validation for APIs
- Building middleware (auth, logging, rate limiting)
- Adding caching, background jobs, or structured logging (see references/operational-patterns.md)

## REST API Structure

Resource naming, URL structure, status codes, pagination, filtering, and versioning are owned by the **api-design** skill — read that when shaping the contract. This skill covers the implementation underneath the contract (repositories, services, middleware, queries).

## Repository Pattern

```typescript
// Abstract data access logic
interface ProductRepository {
  findAll(filters?: ProductFilters): Promise<Product[]>
  findById(id: string): Promise<Product | null>
  create(data: CreateProductDto): Promise<Product>
  update(id: string, data: UpdateProductDto): Promise<Product>
  delete(id: string): Promise<void>
}

class SupabaseProductRepository implements ProductRepository {
  async findAll(filters?: ProductFilters): Promise<Product[]> {
    let query = supabase.from('products').select('*')

    if (filters?.status) {
      query = query.eq('status', filters.status)
    }

    if (filters?.limit) {
      query = query.limit(filters.limit)
    }

    const { data, error } = await query

    if (error) throw new Error(error.message)
    return data
  }

  // Other methods...
}
```

## Service Layer Pattern

```typescript
// Business logic separated from data access
class ProductService {
  constructor(private productRepo: ProductRepository) {}

  async searchProducts(query: string, limit: number = 10): Promise<Product[]> {
    // Business logic
    const embedding = await generateEmbedding(query)
    const results = await this.vectorSearch(embedding, limit)

    // Fetch full data
    const products = await this.productRepo.findByIds(results.map(r => r.id))

    // Sort by similarity
    return products.sort((a, b) => {
      const scoreA = results.find(r => r.id === a.id)?.score || 0
      const scoreB = results.find(r => r.id === b.id)?.score || 0
      return scoreA - scoreB
    })
  }

  private async vectorSearch(embedding: number[], limit: number) {
    // Vector search implementation
  }
}
```

## Middleware Pattern

```typescript
// Request/response processing pipeline
export function withAuth(handler: NextApiHandler): NextApiHandler {
  return async (req, res) => {
    const token = req.headers.authorization?.replace('Bearer ', '')

    if (!token) {
      return res.status(401).json({ error: 'Unauthorized' })
    }

    try {
      const user = await verifyToken(token)
      req.user = user
      return handler(req, res)
    } catch (error) {
      return res.status(401).json({ error: 'Invalid token' })
    }
  }
}

// Usage
export default withAuth(async (req, res) => {
  // Handler has access to req.user
})
```

## Database Patterns

### Query Optimization

```typescript
// Good: select only needed columns
const { data } = await supabase
  .from('products')
  .select('id, name, status, price')
  .eq('status', 'active')
  .order('price', { ascending: false })
  .limit(10)

// Bad: select everything
const { data } = await supabase
  .from('products')
  .select('*')
```

### N+1 Query Prevention

```typescript
// Bad: N+1 query problem
const products = await getProducts()
for (const product of products) {
  product.vendor = await getVendor(product.vendor_id)  // N queries
}

// Good: batch fetch
const products = await getProducts()
const vendorIds = products.map(p => p.vendor_id)
const vendors = await getVendors(vendorIds)  // 1 query
const vendorMap = new Map(vendors.map(v => [v.id, v]))

products.forEach(product => {
  product.vendor = vendorMap.get(product.vendor_id)
})
```

### Transaction Pattern

```typescript
async function createProductWithInventory(
  productData: CreateProductDto,
  inventoryData: CreateInventoryDto
) {
  // Use Supabase transaction
  const { data, error } = await supabase.rpc('create_product_with_inventory', {
    product_data: productData,
    inventory_data: inventoryData
  })

  if (error) throw new Error('Transaction failed')
  return data
}

// Backing SQL function (Supabase/Postgres) wraps both inserts in one
// transaction and rolls back automatically on any exception.
```

## Error Handling Patterns

### Centralized Error Handler

```typescript
class ApiError extends Error {
  constructor(
    public statusCode: number,
    public message: string,
    public isOperational = true
  ) {
    super(message)
    Object.setPrototypeOf(this, ApiError.prototype)
  }
}

export function errorHandler(error: unknown, req: Request): Response {
  if (error instanceof ApiError) {
    return NextResponse.json({
      success: false,
      error: error.message
    }, { status: error.statusCode })
  }

  if (error instanceof z.ZodError) {
    return NextResponse.json({
      success: false,
      error: 'Validation failed',
      details: error.errors
    }, { status: 400 })
  }

  // Log unexpected errors
  console.error('Unexpected error:', error)

  return NextResponse.json({
    success: false,
    error: 'Internal server error'
  }, { status: 500 })
}

// Usage
export async function GET(request: Request) {
  try {
    const data = await fetchData()
    return NextResponse.json({ success: true, data })
  } catch (error) {
    return errorHandler(error, request)
  }
}
```

### Retry with Exponential Backoff

```typescript
async function fetchWithRetry<T>(
  fn: () => Promise<T>,
  maxRetries = 3
): Promise<T> {
  let lastError: Error

  for (let i = 0; i < maxRetries; i++) {
    try {
      return await fn()
    } catch (error) {
      lastError = error as Error

      if (i < maxRetries - 1) {
        // Exponential backoff: 1s, 2s, 4s
        const delay = Math.pow(2, i) * 1000
        await new Promise(resolve => setTimeout(resolve, delay))
      }
    }
  }

  throw lastError!
}

// Usage
const data = await fetchWithRetry(() => fetchFromAPI())
```

## Authentication & Authorization

### JWT Token Validation

```typescript
import jwt from 'jsonwebtoken'

interface JWTPayload {
  userId: string
  email: string
  role: 'admin' | 'user'
}

export function verifyToken(token: string): JWTPayload {
  try {
    const payload = jwt.verify(token, process.env.JWT_SECRET!) as JWTPayload
    return payload
  } catch (error) {
    throw new ApiError(401, 'Invalid token')
  }
}

export async function requireAuth(request: Request) {
  const token = request.headers.get('authorization')?.replace('Bearer ', '')

  if (!token) {
    throw new ApiError(401, 'Missing authorization token')
  }

  return verifyToken(token)
}

// Usage in API route
export async function GET(request: Request) {
  const user = await requireAuth(request)

  const data = await getDataForUser(user.userId)

  return NextResponse.json({ success: true, data })
}
```

### Role-Based Access Control

```typescript
type Permission = 'read' | 'write' | 'delete' | 'admin'

interface User {
  id: string
  role: 'admin' | 'moderator' | 'user'
}

const rolePermissions: Record<User['role'], Permission[]> = {
  admin: ['read', 'write', 'delete', 'admin'],
  moderator: ['read', 'write', 'delete'],
  user: ['read', 'write']
}

export function hasPermission(user: User, permission: Permission): boolean {
  return rolePermissions[user.role].includes(permission)
}

export function requirePermission(permission: Permission) {
  return (handler: (request: Request, user: User) => Promise<Response>) => {
    return async (request: Request) => {
      const user = await requireAuth(request)

      if (!hasPermission(user, permission)) {
        throw new ApiError(403, 'Insufficient permissions')
      }

      return handler(request, user)
    }
  }
}

// Usage - HOF wraps the handler
export const DELETE = requirePermission('delete')(
  async (request: Request, user: User) => {
    // Handler receives authenticated user with verified permission
    return new Response('Deleted', { status: 200 })
  }
)
```

## Rate Limiting

### Simple In-Memory Rate Limiter

```typescript
class RateLimiter {
  private requests = new Map<string, number[]>()

  async checkLimit(
    identifier: string,
    maxRequests: number,
    windowMs: number
  ): Promise<boolean> {
    const now = Date.now()
    const requests = this.requests.get(identifier) || []

    // Remove old requests outside window
    const recentRequests = requests.filter(time => now - time < windowMs)

    if (recentRequests.length >= maxRequests) {
      return false  // Rate limit exceeded
    }

    // Add current request
    recentRequests.push(now)
    this.requests.set(identifier, recentRequests)

    return true
  }
}

const limiter = new RateLimiter()

export async function GET(request: Request) {
  const ip = request.headers.get('x-forwarded-for') || 'unknown'

  const allowed = await limiter.checkLimit(ip, 100, 60000)  // 100 req/min

  if (!allowed) {
    return NextResponse.json({
      error: 'Rate limit exceeded'
    }, { status: 429 })
  }

  // Continue with request
}
```

## Operational Patterns

Read `references/operational-patterns.md` when adding caching, queues, or structured logging — it covers Redis/cache-aside caching, background job queues, and structured logging.

## Bundled resources

- `template.md` — fill-in skeleton wiring repository → service → route for a new feature. Start here when scaffolding a resource from scratch; has a pre-ship checklist at the bottom.
- `examples/sample.md` — one complete worked example (invoice listing/creation) showing the skeleton filled in for a real feature, including why each layer earns its place.
- `references/operational-patterns.md` — caching, queues, structured logging (see above).
- `references/failure-modes-and-decisions.md` — read when a pattern above is misbehaving, or before committing to one: pattern-selection decision table plus failure modes for transactions, retries, rate limiting, auth, and query optimization (e.g. why the in-memory rate limiter breaks serverless/multi-instance deploys).
- `scripts/validate.sh [path]` — run against a feature you just wrote (or generated from `template.md`) to catch `select('*')`, N+1 loops, hardcoded JWT secrets, swallowed `.catch()` errors, and service-layer db-client leaks. Exits non-zero on any warning.
