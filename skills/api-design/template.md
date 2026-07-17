<!--
TEMPLATE — API Endpoint Design
Fill-in skeleton for the primary output of the api-design skill: a design doc
for one endpoint or one small family of endpoints (e.g. a resource's full
CRUD set, or one non-CRUD action). Delete this comment block before sharing.

How to use:
1. Copy this file (or paste its structure into chat/PR description).
2. Fill every section — comments tell you what belongs there and point back
   to the relevant SKILL.md section when a decision needs the fuller rules.
3. Run scripts/validate.sh against the filled-in file to catch missing
   sections and naming-convention slips before you show it to anyone.
4. See examples/sample.md for a filled-in reference.
-->

# API Design: <Resource or Feature Name>

<!-- One or two sentences: what this endpoint (or endpoint family) does and why it exists. -->

## Endpoints

<!--
List every method+path this design covers. Follow SKILL.md > Resource Design:
plural nouns, kebab-case, no verbs in the URL except for non-CRUD actions
(POST /resource/:id/cancel-style). One row per endpoint.
-->

| Method | Path | Description |
|--------|------|-------------|
| GET    | /api/v1/<resources> | List <resources> |
| GET    | /api/v1/<resources>/:id | Fetch one <resource> |
| POST   | /api/v1/<resources> | Create a <resource> |

## Resource Shape

<!-- The canonical JSON representation of ONE instance of the resource, as it appears inside "data". -->

```json
{
  "id": "",
  "": ""
}
```

## Request

### Path / Query Parameters

<!-- Every parameter the endpoints accept. Mark required vs optional. -->

| Name | In | Type | Required | Description |
|------|----|------|----------|-------------|
| id | path | string | yes | Resource identifier |

### Filtering / Sorting (list endpoints only)

<!--
Only fill in if there's a GET list endpoint. Follow SKILL.md > Filtering,
Sorting, and Search — bracket notation for comparisons, comma-separated for
multi-value, `-field` prefix for descending sort.
-->

```
GET /api/v1/<resources>?<filter>=<value>&sort=<field>
```

### Body Schema (POST / PUT / PATCH)

<!-- Validation schema in whatever the target stack uses (Zod/Pydantic/JSON Schema/Bean Validation). One block per method if they differ (e.g. PATCH makes every field optional). -->

```typescript
// POST /api/v1/<resources>
{
}
```

## Response

### Success

<!-- Status code + full envelope. Pick the envelope style (Option A wrapped vs Option B flat) per SKILL.md > Response Envelope Variants and note the choice explicitly if it differs from the project default. -->

```
HTTP/1.1 <status> <reason>
```

```json
{
  "data": {}
}
```

### Collection / Pagination (list endpoints only)

<!--
Decide offset vs cursor using SKILL.md > Pagination > "When to Use Which".
State the choice and why in one line, then show the shape.
-->

Pagination style: <!-- offset | cursor --> — because <!-- one-line reason -->

```json
{
  "data": [],
  "meta": {}
}
```

### Error Cases

<!-- Every non-2xx this endpoint can return. Use the standard error envelope from SKILL.md > Response Format > Error Response. -->

| Status | Error code | When it fires |
|--------|-----------|----------------|
| 400 | | |
| 401 | | |
| 403 | | |
| 404 | | |
| 409 | | |
| 422 | | |

## Auth & Authorization

<!--
- Auth mechanism: bearer token / API key / other (SKILL.md > Authentication and Authorization).
- Who can call this: anonymous / any authenticated user / owner-only / role-gated.
- Ownership or role check, in one line of pseudocode if non-obvious.
-->

- Auth: 
- Access rule: 

## Rate Limiting

<!-- Pick a tier from SKILL.md > Rate Limiting > "Rate Limit Tiers", or justify a custom one. -->

| Tier | Limit | Window |
|------|-------|--------|
| | | |

## Versioning Notes

<!--
Is this a new endpoint (no version impact) or a change to an existing one?
If it changes existing behavior, classify per SKILL.md > Versioning >
"Versioning Strategy" — breaking vs non-breaking — and state the plan.
-->

- Breaking change? <!-- yes/no -->
- If yes: deprecation/sunset plan for the old version:

## Checklist

<!-- Copy from SKILL.md > API Design Checklist, check off before shipping. -->

- [ ] Resource URL follows naming conventions (plural, kebab-case, no verbs)
- [ ] Correct HTTP method used
- [ ] Appropriate status codes returned
- [ ] Input validated with schema
- [ ] Error responses follow standard format with codes and messages
- [ ] Pagination implemented for list endpoints
- [ ] Authentication required (or explicitly marked public)
- [ ] Authorization checked
- [ ] Rate limiting configured
- [ ] Response does not leak internal details
- [ ] Consistent naming with existing endpoints
- [ ] Documented (OpenAPI/Swagger spec updated)
