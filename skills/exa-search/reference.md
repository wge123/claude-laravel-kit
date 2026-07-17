# Exa Search — Reference

Deeper material that would otherwise bloat SKILL.md: the fuller tool
catalog, a decision table for picking a tool, query-crafting detail, and
failure modes. SKILL.md covers the two tools this repo's Exa MCP config
confirms are live (`web_search_exa`, `get_code_context_exa`) plus the
day-to-day patterns — read this file when you need a tool beyond those two,
or when a search is failing and you need to know why.

## Full tool catalog (verify before use)

Exa's MCP server (`exa-mcp-server`) has shipped several tool surfaces across
versions. Only `web_search_exa` and `get_code_context_exa` are confirmed
against this repo's current config (see SKILL.md). Everything below is
**version-dependent** — some are enabled by default, some are opt-in via the
server's `tools` config, some are deprecated-but-present, and older/newer
server builds may not expose all of them. Before depending on any of these
in a script or prompt, check what's actually registered (ask Claude to list
available MCP tools, or check the running server's `tools` config).

| Tool | Status (as of Exa MCP, 2026) | Purpose |
|---|---|---|
| `web_search_exa` | Default-on | General web search, confirmed in this repo |
| `web_fetch_exa` | Default-on | Fetch full clean-markdown content of one or more known URLs (no search, just retrieval) |
| `web_search_advanced_exa` | Opt-in | `web_search_exa` with full filter control: domains, date ranges, category, subpage crawling |
| `get_code_context_exa` | Deprecated but present | Code examples / API docs from GitHub, Stack Overflow, doc sites — confirmed in this repo |
| `company_research_exa` | Deprecated but present | Structured company research (funding, team, product) |
| `crawling_exa` | Deprecated but present | Crawl a specific URL/site beyond a single page |
| `linkedin_search_exa` | Deprecated but present | LinkedIn-scoped people/company search |
| `people_search_exa` | Deprecated but present | General people search across the web |
| `deep_researcher_start` / `deep_researcher_check` | Deprecated but present | Kick off an async multi-step research job, then poll it |
| `deep_search_exa` | Deprecated but present | Single-call deep research (synchronous variant) |
| `agent_create_run` / `agent_wait_for_run` / `agent_get_run_output` / `agent_cancel_run` | Opt-in, auth-gated | Newer async "Agent" primitives superseding the deep-research tools: create a run, poll it, pull structured output + citations + cost, or cancel it |

If a "deprecated but present" tool disappears from a future server
upgrade, its replacement is almost always `web_search_advanced_exa`
(for company/people/domain-scoped search) or the `agent_*` run tools
(for anything that was async deep research).

## Decision table: which tool for which ask

| User ask | Tool | Notes |
|---|---|---|
| "What's the latest on X" / current events | `web_search_exa` | `category: "news"` if the server supports it |
| Code example / API usage / "how do I call X in library Y" | `get_code_context_exa` | Prefer over `web_search_exa` — it's tuned for GitHub/Stack Overflow/doc content |
| Company funding, size, product, competitors | `company_research_exa` if present, else `web_search_exa` with `category: "company"` | |
| Find a person / professional profile | `people_search_exa` / `linkedin_search_exa` if present, else `web_search_exa` with `site:linkedin.com/in` | LinkedIn results are inconsistently indexable — treat as best-effort |
| Retrieve full content of a URL you already have | `web_fetch_exa` if present, else the built-in `WebFetch` tool | Don't re-search for a URL you already hold |
| Multi-step research needing synthesis across many sources | `deep_researcher_start`/`check` or `agent_create_run`/`wait`/`get_run_output` if present | Otherwise fall back to the `deep-research` skill, which orchestrates multiple `web_search_exa` calls manually |
| Crawl beyond one page (site section, docs tree) | `crawling_exa` if present | Otherwise multiple targeted `web_search_exa` calls with `site:` |

## Query crafting

- **Operators work inside `query`**: `site:domain.com`, `intitle:`, quoted
  exact phrases (`"exact phrase"`), `-exclude`. Exa's neural search still
  respects these as filters on top of semantic matching.
- **Be concrete, not keyword-soupy.** Exa is a neural/semantic search — a
  natural-language query ("recent post-mortems on Postgres connection pool
  exhaustion") outperforms a keyword list ("postgres pool exhaustion
  postmortem"), unlike classic keyword search engines.
- **Date-bound explicitly when recency matters.** If the server exposes
  `startPublishedDate`/`endPublishedDate` (via `web_search_advanced_exa`),
  use them instead of stuffing a year into the query string — "2026" in the
  query text biases relevance scoring but doesn't filter results the way a
  real date range does.
- **`category` narrows relevance scoring**, it doesn't hard-filter. Values
  seen in the wild: `company`, `research paper`, `news`, `people`,
  `financial report`, `personal site`. Omit it for general queries — a wrong
  category can suppress good results rather than just deprioritize bad ones.
- **`numResults`**: keep it low (3-5) for a quick lookup you'll only skim;
  raise it (8-10) when you need enough source diversity to cross-check a
  claim before stating it as fact.
- **`tokensNum` on `get_code_context_exa`**: 1000-2000 for "give me the one
  function signature", 5000+ when you need surrounding context to
  understand how a library's pieces fit together.

## Failure modes

| Symptom | Likely cause | What to do |
|---|---|---|
| Empty or near-empty results | Query too narrow, too recent (not yet indexed), or category mismatch | Broaden the query, drop `category`, or fall back to `WebSearch` |
| Results are all SEO/content-farm pages | Query too generic | Add `site:` scoping or quoted phrases to narrow |
| Tool call errors with "unknown tool" | Assumed a tool from the catalog above that this server build doesn't expose | Fall back to `web_search_exa` / `get_code_context_exa`, the two confirmed tools; don't hardcode assumptions about the rest |
| MCP server not responding at all | Server not configured or `EXA_API_KEY` missing/invalid | Check `~/.claude.json` for the `exa-web-search` entry (see SKILL.md "MCP Requirement"); the key must be a live Exa API key |
| Stale-looking results despite `livecrawl` | `livecrawl` defaults to `fallback` (only live-crawls when cache is thin) | Explicitly request live crawling if the server param allows, or note staleness in the output rather than presenting a cached result as current |
| Citations point to dead links | Exa indexed a page that's since moved/removed | Don't silently drop the finding — keep the citation but flag it as unverified in `template.md`'s Sources section |

## Related skills, in more depth

- `deep-research` — orchestrates Exa + Firecrawl together for a full
  multi-source research workflow with a written, cited report. Reach for
  this instead of hand-rolling multiple exa-search calls when the ask is
  genuinely a research report, not a quick lookup.
- `docs` (Context7-backed) — prefer this over `get_code_context_exa` when
  the target is a specific, known library's official docs rather than
  general code examples scraped from the web.
