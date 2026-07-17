# Sample grilling session (excerpt)

Plan under interview: "Add a Redis cache in front of the checkout API's
`GET /cart/:id` read path."

This shows three consecutive question turns and the closing turn, using
the shapes from `template.md`. A real session may run longer or shorter —
this is the pattern, not a length target.

---

**Turn 1**

Found `CartRepository::find()` currently reads straight from Postgres on
every call, no existing cache layer in this service.

**Q:** Where does the cache sit — read-through inside `CartRepository`, or
a separate decorator the controller calls explicitly?

My recommendation: read-through inside `CartRepository` — callers stay
unaware a cache exists, and it's the only read path today so there's
nothing to keep in sync.

> User: read-through, agreed.

---

**Turn 2**

**Q:** When a cart is updated, do we invalidate the cache entry
immediately on write, or let it expire on a TTL?

My recommendation: invalidate on write *and* keep a short TTL (~30s) as a
backstop — carts update from two code paths (checkout + admin refunds)
and a missed invalidation on either one would serve stale totals.

> User: yes, both.

---

**Turn 3**

**Q:** If Redis is unreachable, does the read path fail the request or
fall back to Postgres?

My recommendation: fall back to Postgres and log a warning — a cache
outage shouldn't take down checkout, and the read path is cheap enough
that Postgres can absorb full traffic short-term.

> User: fall back, but page us if the fallback rate crosses 5% — add that
> to the plan.

---

**Closing turn**

```
## Shared understanding reached

Decisions locked in:
- Cache placement — read-through inside CartRepository
- Invalidation — on write, plus 30s TTL backstop
- Redis outage handling — fall back to Postgres, log + alert at >5% fallback rate

Deferred / explicitly punted:
- Cache key namespacing/versioning strategy — user said "not worth a question, just prefix with `cart:v1:`"

Ready to build. Proceeding unless you say otherwise.
```
