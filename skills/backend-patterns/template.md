# Backend Feature Skeleton

A fill-in skeleton for the primary artifact this skill produces: a new
server-side feature/resource wired through the repository → service → route
layers, with error handling, auth, and rate limiting slotted in. Copy this,
replace every `{Placeholder}` / `{placeholder}` token, and delete whichever
optional layers the feature doesn't need (see comments).

Naming convention used below: `{Resource}` = PascalCase singular (e.g.
`Invoice`), `{resource}` = camelCase singular (e.g. `invoice`), `{resources}`
= plural table/route segment (e.g. `invoices`).

```typescript
// ---------------------------------------------------------------------------
// 1. Types / DTOs — keep these next to the repository, not scattered in routes
// ---------------------------------------------------------------------------
export interface {Resource} {
  id: string
  // TODO: domain fields
}

export interface {Resource}Filters {
  // TODO: only fields callers actually filter by — don't speculate
}

export interface Create{Resource}Dto {
  // TODO: fields required to create one — no `id`, no server-owned fields
}

export interface Update{Resource}Dto {
  // TODO: usually Partial<Create{Resource}Dto>
}

// ---------------------------------------------------------------------------
// 2. Repository — the ONLY layer that talks to the database/ORM/query client.
//    Skip this layer entirely for a single trivial CRUD resource with no
//    caching/testing need (rung 1 of the dependency ladder: don't add the
//    interface if nothing will ever swap the implementation).
// ---------------------------------------------------------------------------
export interface {Resource}Repository {
  findAll(filters?: {Resource}Filters): Promise<{Resource}[]>
  findById(id: string): Promise<{Resource} | null>
  create(data: Create{Resource}Dto): Promise<{Resource}>
  update(id: string, data: Update{Resource}Dto): Promise<{Resource}>
  delete(id: string): Promise<void>
}

class Supabase{Resource}Repository implements {Resource}Repository {
  async findAll(filters?: {Resource}Filters): Promise<{Resource}[]> {
    let query = supabase
      .from('{resources}')
      // NOTE: name every column you need — never `select('*')`, see
      // scripts/validate.sh which flags this.
      .select('id, /* TODO: columns */')

    // TODO: apply filters with .eq()/.in()/etc, never string-concat SQL
    // TODO: apply .limit() — unbounded findAll() is a production incident

    const { data, error } = await query
    if (error) throw new Error(error.message)
    return data
  }

  async findById(id: string): Promise<{Resource} | null> { /* TODO */ throw new Error('not implemented') }
  async create(data: Create{Resource}Dto): Promise<{Resource}> { /* TODO */ throw new Error('not implemented') }
  async update(id: string, data: Update{Resource}Dto): Promise<{Resource}> { /* TODO */ throw new Error('not implemented') }
  async delete(id: string): Promise<void> { /* TODO */ throw new Error('not implemented') }
}

// ---------------------------------------------------------------------------
// 3. Service — business logic only. If this file would just forward every
//    call 1:1 to the repository with no added logic, delete it and call the
//    repository directly from the route (YAGNI — don't add a layer that
//    does nothing).
// ---------------------------------------------------------------------------
class {Resource}Service {
  constructor(private repo: {Resource}Repository) {}

  // TODO: name methods after what the caller wants ("activate", "reconcile",
  // "searchByX"), not CRUD verbs the repository already exposes.
}

// ---------------------------------------------------------------------------
// 4. Route handler — auth, rate limit, validation, then delegate. Every
//    branch that can throw must funnel through errorHandler (see
//    "Error Handling Patterns" in SKILL.md) so failures return a consistent
//    envelope instead of leaking stack traces or hanging.
// ---------------------------------------------------------------------------
export async function GET(request: Request) {
  try {
    const ip = request.headers.get('x-forwarded-for') || 'unknown'
    const allowed = await limiter.checkLimit(ip, /* TODO max */ 100, /* TODO windowMs */ 60000)
    if (!allowed) {
      return NextResponse.json({ success: false, error: 'Rate limit exceeded' }, { status: 429 })
    }

    // const user = await requireAuth(request)  // TODO: uncomment if not public

    // TODO: parse + validate query params (zod) before hitting the service

    const data = await {resource}Service.findAll(/* TODO filters */)
    return NextResponse.json({ success: true, data })
  } catch (error) {
    return errorHandler(error, request)
  }
}

export async function POST(request: Request) {
  try {
    const user = await requireAuth(request)
    const body = await request.json()
    // TODO: const parsed = create{Resource}Schema.parse(body) — let ZodError
    // fall through to errorHandler, don't hand-roll field checks.

    const data = await {resource}Service.create(/* parsed */ body)
    return NextResponse.json({ success: true, data }, { status: 201 })
  } catch (error) {
    return errorHandler(error, request)
  }
}
```

## Checklist before shipping

- [ ] Every repository query names its columns (no `select('*')`)
- [ ] No `await` inside a `for`/`.map()` loop over repository/db calls (batch instead — N+1)
- [ ] Every route handler wraps its body in try/catch → `errorHandler`
- [ ] Mutating routes (`POST`/`PATCH`/`DELETE`) validate the body before touching the service
- [ ] Auth-required routes call `requireAuth`/`requirePermission` before any data access
- [ ] Rate limiting is present on any publicly reachable route; if deployed serverless/multi-instance, confirm the limiter is NOT the in-memory `RateLimiter` (see `references/failure-modes-and-decisions.md`)
- [ ] Multi-step writes that must be atomic go through a transaction (RPC or explicit transaction client), not sequential awaited calls
