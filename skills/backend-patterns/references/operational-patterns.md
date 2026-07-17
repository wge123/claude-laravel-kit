# Operational Patterns

Caching, background jobs/queues, and structured logging for backend services. Read this when adding caching, queues, or structured logging to a service.

## Caching Strategies

### Redis Caching Layer

```typescript
class CachedProductRepository implements ProductRepository {
  constructor(
    private baseRepo: ProductRepository,
    private redis: RedisClient
  ) {}

  async findById(id: string): Promise<Product | null> {
    // Check cache first
    const cached = await this.redis.get(`product:${id}`)

    if (cached) {
      return JSON.parse(cached)
    }

    // Cache miss - fetch from database
    const product = await this.baseRepo.findById(id)

    if (product) {
      // Cache for 5 minutes
      await this.redis.setex(`product:${id}`, 300, JSON.stringify(product))
    }

    return product
  }

  async invalidateCache(id: string): Promise<void> {
    await this.redis.del(`product:${id}`)
  }
}
```

### Cache-Aside Pattern

```typescript
async function getProductWithCache(id: string): Promise<Product> {
  const cacheKey = `product:${id}`

  // Try cache
  const cached = await redis.get(cacheKey)
  if (cached) return JSON.parse(cached)

  // Cache miss - fetch from DB
  const product = await db.products.findUnique({ where: { id } })

  if (!product) throw new Error('Product not found')

  // Update cache
  await redis.setex(cacheKey, 300, JSON.stringify(product))

  return product
}
```

## Background Jobs & Queues

### Simple Queue Pattern

```typescript
class JobQueue<T> {
  private queue: T[] = []
  private processing = false

  async add(job: T): Promise<void> {
    this.queue.push(job)

    if (!this.processing) {
      this.process()
    }
  }

  private async process(): Promise<void> {
    this.processing = true

    while (this.queue.length > 0) {
      const job = this.queue.shift()!

      try {
        await this.execute(job)
      } catch (error) {
        console.error('Job failed:', error)
      }
    }

    this.processing = false
  }

  private async execute(job: T): Promise<void> {
    // Job execution logic
  }
}

// Usage for indexing products for search
interface IndexJob {
  productId: string
}

const indexQueue = new JobQueue<IndexJob>()

export async function POST(request: Request) {
  const { productId } = await request.json()

  // Add to queue instead of blocking
  await indexQueue.add({ productId })

  return NextResponse.json({ success: true, message: 'Job queued' })
}
```

## Logging & Monitoring

### Structured Logging

```typescript
interface LogContext {
  userId?: string
  requestId?: string
  method?: string
  path?: string
  [key: string]: unknown
}

class Logger {
  log(level: 'info' | 'warn' | 'error', message: string, context?: LogContext) {
    const entry = {
      timestamp: new Date().toISOString(),
      level,
      message,
      ...context
    }

    console.log(JSON.stringify(entry))
  }

  info(message: string, context?: LogContext) {
    this.log('info', message, context)
  }

  warn(message: string, context?: LogContext) {
    this.log('warn', message, context)
  }

  error(message: string, error: Error, context?: LogContext) {
    this.log('error', message, {
      ...context,
      error: error.message,
      stack: error.stack
    })
  }
}

const logger = new Logger()

// Usage
export async function GET(request: Request) {
  const requestId = crypto.randomUUID()

  logger.info('Fetching products', {
    requestId,
    method: 'GET',
    path: '/api/products'
  })

  try {
    const products = await fetchProducts()
    return NextResponse.json({ success: true, data: products })
  } catch (error) {
    logger.error('Failed to fetch products', error as Error, { requestId })
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
```
