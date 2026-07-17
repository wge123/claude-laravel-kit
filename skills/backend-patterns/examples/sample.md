# Worked Example: Invoice Listing + Creation Endpoint

A complete, realistic instance of the layered pattern from `template.md` —
repository, service, and route wired together for one resource. Trimmed to
what a real PR would contain: no speculative methods, no unused layers.

```typescript
// lib/invoices/types.ts
export interface Invoice {
  id: string
  customerId: string
  amountCents: number
  status: 'draft' | 'sent' | 'paid' | 'void'
  createdAt: string
}

export interface InvoiceFilters {
  status?: Invoice['status']
  customerId?: string
}

export interface CreateInvoiceDto {
  customerId: string
  amountCents: number
}

// lib/invoices/repository.ts
export interface InvoiceRepository {
  findAll(filters?: InvoiceFilters): Promise<Invoice[]>
  findById(id: string): Promise<Invoice | null>
  create(data: CreateInvoiceDto): Promise<Invoice>
}

class SupabaseInvoiceRepository implements InvoiceRepository {
  async findAll(filters?: InvoiceFilters): Promise<Invoice[]> {
    let query = supabase
      .from('invoices')
      .select('id, customer_id, amount_cents, status, created_at')
      .order('created_at', { ascending: false })
      .limit(50) // never unbounded — see checklist in template.md

    if (filters?.status) query = query.eq('status', filters.status)
    if (filters?.customerId) query = query.eq('customer_id', filters.customerId)

    const { data, error } = await query
    if (error) throw new Error(error.message)
    return data.map(rowToInvoice)
  }

  async findById(id: string): Promise<Invoice | null> {
    const { data, error } = await supabase
      .from('invoices')
      .select('id, customer_id, amount_cents, status, created_at')
      .eq('id', id)
      .maybeSingle()

    if (error) throw new Error(error.message)
    return data ? rowToInvoice(data) : null
  }

  async create(data: CreateInvoiceDto): Promise<Invoice> {
    const { data: row, error } = await supabase
      .from('invoices')
      .insert({
        customer_id: data.customerId,
        amount_cents: data.amountCents,
        status: 'draft',
      })
      .select('id, customer_id, amount_cents, status, created_at')
      .single()

    if (error) throw new Error(error.message)
    return rowToInvoice(row)
  }
}

function rowToInvoice(row: any): Invoice {
  return {
    id: row.id,
    customerId: row.customer_id,
    amountCents: row.amount_cents,
    status: row.status,
    createdAt: row.created_at,
  }
}

// lib/invoices/service.ts
// Real business logic here (validating the customer exists, and refusing to
// invoice a customer with no verified payment method) — this is why the
// service layer earns its keep instead of being a pass-through.
class InvoiceService {
  constructor(
    private invoiceRepo: InvoiceRepository,
    private customerRepo: CustomerRepository
  ) {}

  async listInvoices(filters?: InvoiceFilters): Promise<Invoice[]> {
    return this.invoiceRepo.findAll(filters)
  }

  async createInvoice(data: CreateInvoiceDto): Promise<Invoice> {
    const customer = await this.customerRepo.findById(data.customerId)
    if (!customer) {
      throw new ApiError(404, 'Customer not found')
    }
    if (!customer.hasVerifiedPaymentMethod) {
      throw new ApiError(422, 'Customer has no verified payment method')
    }

    return this.invoiceRepo.create(data)
  }
}

const invoiceService = new InvoiceService(
  new SupabaseInvoiceRepository(),
  new SupabaseCustomerRepository()
)

// app/api/invoices/route.ts
import { z } from 'zod'

const createInvoiceSchema = z.object({
  customerId: z.string().uuid(),
  amountCents: z.number().int().positive(),
})

const limiter = new RateLimiter()

export async function GET(request: Request) {
  try {
    const ip = request.headers.get('x-forwarded-for') || 'unknown'
    const allowed = await limiter.checkLimit(ip, 100, 60_000)
    if (!allowed) {
      return NextResponse.json({ success: false, error: 'Rate limit exceeded' }, { status: 429 })
    }

    const user = await requireAuth(request)

    const url = new URL(request.url)
    const status = url.searchParams.get('status') as Invoice['status'] | null

    const data = await invoiceService.listInvoices({
      customerId: user.userId,
      status: status ?? undefined,
    })

    return NextResponse.json({ success: true, data })
  } catch (error) {
    return errorHandler(error, request)
  }
}

export const POST = requirePermission('write')(async (request: Request) => {
  try {
    const body = await request.json()
    const parsed = createInvoiceSchema.parse(body) // ZodError -> errorHandler -> 400

    const data = await invoiceService.createInvoice(parsed)
    return NextResponse.json({ success: true, data }, { status: 201 })
  } catch (error) {
    return errorHandler(error, request)
  }
})
```

## Why this shape

- **Repository** owns the `snake_case` (DB) ↔ `camelCase` (domain) translation
  and column selection — nothing above it ever sees a raw Supabase row.
- **Service** holds the one piece of real logic (payment-method gate) that
  isn't just CRUD — that's the bar for a service layer to be worth having
  (see `references/failure-modes-and-decisions.md`, "Pattern selection").
- **Route** does only: rate limit → auth/permission → validate → delegate →
  catch. Every branch funnels through `errorHandler` so a thrown `ApiError`,
  a `ZodError`, or an unexpected exception all resolve to a consistent
  `{ success, error }` envelope with the right status code.
