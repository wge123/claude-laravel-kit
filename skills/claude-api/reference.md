# Reference: Claude API Deep Detail

Depth that SKILL.md deliberately leaves out to stay a lean workflow core.
Read this when you hit an edge case, need a complete option list, or a
`messages.create` call is failing in a way the basic examples don't explain.

## Content block types

A `message.content` array can hold any of these; a single response commonly
mixes several:

| Type | Appears in | Notes |
|------|-----------|-------|
| `text` | request + response | plain text |
| `image` | request only | `source.type` = `base64` or `url`; see Vision limits below |
| `document` | request only | PDFs (native support, no OCR step needed) |
| `tool_use` | response | `id`, `name`, `input` (already-parsed JSON) |
| `tool_result` | request only | must set `tool_use_id`; set `is_error: true` on failure so the model knows the call failed vs. succeeded with that content |
| `thinking` | response (extended thinking on) | `thinking` text + `signature` — pass the whole block back verbatim on the next turn, don't edit it |
| `redacted_thinking` | response (rare) | encrypted; some reasoning got flagged, opaque — still must be passed back verbatim |
| `server_tool_use` / `web_search_tool_result` | response (server-side tools) | Claude executed the tool itself (web search, code execution) — no round-trip needed |

## Stop reasons

| `stop_reason` | Meaning | What to do |
|---|---|---|
| `end_turn` | Model finished naturally | Done |
| `max_tokens` | Hit the `max_tokens` cap mid-generation | Response is truncated — raise `max_tokens` or continue the turn |
| `stop_sequence` | Hit a configured `stop_sequences` string | Check `stop_sequence` field for which one |
| `tool_use` | Model wants to call one or more tools | Execute, send `tool_result`s, continue the loop |
| `pause_turn` | Long-running server-side tool use paused mid-turn (e.g. extended web search) | Send the response back unmodified to let it continue |
| `refusal` | Model declined for a safety reason | Don't retry the same input; surface to the user |

## Streaming event sequence

`message_start` → repeated (`content_block_start` → repeated `content_block_delta` → `content_block_stop`) → `message_delta` → `message_stop`, with `ping` keepalives interleaved and an `error` event possible at any point (mid-stream errors are NOT thrown as exceptions by default — you must check for the event).

`content_block_delta.delta.type` varies by block:
- `text_delta` — `.text`
- `input_json_delta` — `.partial_json` (accumulate and `json.loads` only once complete — it's not valid JSON until the block closes)
- `thinking_delta` — `.thinking`
- `signature_delta` — `.signature` (thinking block's signature, arrives after the thinking text)

Both SDKs' `stream()` context manager exposes `.text_stream` for the common
text-only case, `.get_final_message()` to block for the assembled `Message`,
and event iteration for anything else (thinking, tool input deltas).

## Extended thinking — details SKILL.md skips

- `budget_tokens` must be less than `max_tokens`, and is a *target* not a hard cap — actual thinking tokens can vary.
- Minimum useful budget is around 1024 tokens; below that, thinking barely engages.
- When thinking is enabled and tools are used in the same turn, thinking blocks must be preserved in the message history and replayed verbatim on the follow-up turn with the `tool_result` — stripping them breaks the model's continuity and can error.
- `interleaved thinking` (beta) lets Claude think between tool calls, not just before the first one — needed for tool-heavy agentic loops with extended thinking on.
- Thinking content does not get prompt-cached the same way as regular text; check current docs before assuming a cache hit on it.

## Vision — limits that bite in practice

- Supported formats: JPEG, PNG, GIF (non-animated), WebP.
- Max ~5MB per image (base64-encoded) via direct upload; larger needs the Files API.
- Up to 20 images per request (model/plan dependent — verify against current docs for high-volume use).
- Resize the long edge to ≤1568px before sending — the API downsamples internally anyway, and pre-resizing cuts upload time and token cost with no quality loss for most analysis tasks.
- Image tokens are computed from pixel dimensions (`(width × height) / 750` roughly) — a very large image can cost more tokens than the text task around it.

## Prompt caching — mechanics

- Cache breakpoints (`cache_control: {"type": "ephemeral"}`) can be placed on up to 4 blocks per request (system, tools, or message content) — everything before and including a breakpoint is cached as one prefix.
- Minimum cacheable prefix length varies by model (roughly 1024 tokens for Sonnet/Opus, 2048 for Haiku) — caching a short prompt silently does nothing.
- Default TTL is 5 minutes from last use (sliding); a 1-hour TTL option exists for less-frequently-hit but still-reused prefixes — cache writes cost more than a normal input token, cache reads cost much less, so it only pays off with reuse within the TTL.
- Ordering matters: identical prefix bytes required up to the breakpoint. Changing anything upstream of the cache point (including whitespace) invalidates it.
- Check `usage.cache_creation_input_tokens` / `usage.cache_read_input_tokens` on every response during rollout to confirm caching is actually landing — a silent miss (e.g. prefix too short, or a dynamic value sneaking in before the breakpoint) looks identical to a cold call except in this field.

## Batches API — operational limits

- Up to 100,000 requests or 256MB per batch, whichever is smaller.
- Processing window: most batches complete well under 24h; the API guarantees ended-or-cancelled within 24h.
- Results are retrievable for 29 days after batch creation, then expire.
- Batch requests do not count against the standard synchronous rate limits — they have separate batch limits — but a batch response can still contain per-request errors (check `result.type` per entry: `succeeded` / `errored` / `canceled` / `expired`).
- Not truly real-time: don't use for interactive/chat flows, only for bulk offline processing where 50% cost matters more than latency.

## Tool use — options SKILL.md doesn't cover

- `tool_choice`: `{"type": "auto"}` (default, model decides), `{"type": "any"}` (must call some tool), `{"type": "tool", "name": "..."}` (forces one specific tool — the standard trick for structured JSON output), `{"type": "none"}` (no tool calls this turn).
- `disable_parallel_tool_use: true` inside `tool_choice` forces one tool call at a time instead of a batch — useful when tool calls have ordering dependencies the model might otherwise parallelize incorrectly.
- Structured-output pattern: define one tool whose `input_schema` is the JSON shape you want, force it with `tool_choice: {"type": "tool", "name": "..."}`, and read `block.input` directly — cleaner than asking the model to emit JSON in prose and parsing it yourself.
- Server-side (built-in) tools — web search, code execution — are declared like client tools but Claude executes them itself; no `tool_result` round-trip from your code, the result blocks just appear in the response.
- MCP connector (beta): the API can connect directly to a remote MCP server via a beta header, without your process proxying tool calls — relevant if the project already has an MCP server it wants Claude to use server-side.

## Error hierarchy (Python and TS SDKs mirror this)

| Exception | HTTP | Typical cause | Retry? |
|---|---|---|---|
| `BadRequestError` | 400 | Malformed request (bad schema, invalid param combo) | No — fix the request |
| `AuthenticationError` | 401 | Missing/invalid API key | No — fix config |
| `PermissionDeniedError` | 403 | Key lacks access to the model/feature | No |
| `NotFoundError` | 404 | Bad model ID, bad batch/file ID | No |
| `UnprocessableEntityError` | 422 | Request valid JSON but semantically rejected | No |
| `RateLimitError` | 429 | Over requests/tokens-per-minute | Yes — backoff, respect `retry-after` |
| `InternalServerError` | 500/529 | Anthropic-side issue | Yes — backoff |
| `APIConnectionError` | — | Network failure before a response | Yes — backoff |
| `APITimeoutError` | — | Client-side timeout | Yes, with a longer timeout or smaller request |

Both SDKs auto-retry transient errors (`max_retries`, default 2) with
exponential backoff before raising — you're seeing the exception because
retries were exhausted, not necessarily on the first failure. Raise
`max_retries` or wrap with your own backoff for batch/background jobs where
latency matters less than eventual success.

Rate limit headers on every response: `anthropic-ratelimit-requests-limit` /
`-remaining` / `-reset`, and the token equivalents — read these instead of
guessing at backoff timing when running high-volume.

## Token counting without spending a generation

`client.messages.count_tokens(model=..., messages=..., system=..., tools=...)`
returns the input token count for a would-be request without generating a
response — use it to budget context before a real call, especially when
building up long tool-result histories.

## Files API (beta)

Upload a file once (`client.files.create`), get a stable `file_id`, then
reference it by ID in `document`/`image` content blocks across many requests
instead of re-uploading and re-encoding the same bytes every call. Worth it
once the same reference document is used across more than a couple of
requests.

## Decision table

| Need | Use |
|---|---|
| Repeated large system prompt / context across calls | Prompt caching |
| Non-interactive bulk processing, cost > latency | Batches API |
| Force machine-parseable output | Single forced tool with `tool_choice` |
| Multi-step reasoning before answering | Extended thinking |
| Reasoning interleaved with tool calls | Extended thinking + interleaved thinking beta |
| Same file reused across many requests | Files API |
| Web search / code execution without hosting the tool yourself | Server-side (built-in) tools |
| Claude should call an existing MCP server directly | MCP connector (beta) |
| Need input token count before committing to a call | `messages.count_tokens` |
