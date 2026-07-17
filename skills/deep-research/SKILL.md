---
name: deep-research
description: Multi-source deep research using firecrawl and exa MCPs. Searches the web, synthesizes findings, and delivers cited reports with source attribution. Use when the user wants thorough research on any topic with evidence and citations.
origin: ECC
---

# Deep Research

Produce thorough, cited research reports from multiple web sources using firecrawl and exa MCP tools.

## When to Activate

- User asks to research any topic in depth
- Competitive analysis, technology evaluation, or market sizing
- Due diligence on companies, investors, or technologies
- Any question requiring synthesis from multiple sources
- User says "research", "deep dive", "investigate", or "what's the current state of"

## MCP Requirements

At least one of:
- **firecrawl** — `firecrawl_search`, `firecrawl_scrape`, `firecrawl_crawl` (may not be configured — use whichever of these two is available)
- **exa** — confirmed tool surface is `web_search_exa` and `get_code_context_exa` (see `exa-search` skill). If your Exa server exposes additional tools, verify their exact names before depending on them.

Both together give the best coverage, but either alone is workable — use whichever is available. Configure in `~/.claude.json` or `~/.codex/config.toml`. Full parameter lists for each tool: `reference.md` → "MCP tool parameters".

## Bundled Resources

- `template.md` — the report skeleton for Step 5. Copy it, fill every slot, delete the inline comments.
- `reference.md` — read when you hit: unfamiliar MCP tool parameters, a source-quality/confidence judgment call, a failure mode (no MCP configured, conflicting sources, paywalls, rate limits), planning a subagent split, or deciding file-vs-chat delivery.
- `examples/sample.md` — one filled example report (Rust vs Go, condensed) — read for a sense of finished output before writing your first one.
- `scripts/validate.sh <report.md>` — run against your draft before delivering; checks required sections, ordering, source-list formatting, and unfilled placeholders.

## Workflow

### Step 1: Understand the Goal

Ask 1-2 quick clarifying questions:
- "What's your goal — learning, making a decision, or writing something?"
- "Any specific angle or depth you want?"

If the user says "just research it" — skip ahead with reasonable defaults.

### Step 2: Plan the Research

Break the topic into 3-5 research sub-questions. Example:
- Topic: "Impact of AI on healthcare"
  - What are the main AI applications in healthcare today?
  - What clinical outcomes have been measured?
  - What are the regulatory challenges?
  - What companies are leading this space?
  - What's the market size and growth trajectory?

### Step 3: Execute Multi-Source Search

For EACH sub-question, search using available MCP tools:

**With firecrawl:**
```
firecrawl_search(query: "<sub-question keywords>", limit: 8)
```

**With exa:**
```
web_search_exa(query: "<sub-question keywords>", numResults: 8)
```

**Search strategy:**
- Use 2-3 different keyword variations per sub-question
- Mix general and news-focused queries
- Aim for 15-30 unique sources total
- Prioritize: academic, official, reputable news > blogs > forums (full tier table: `reference.md` → "Source quality tiers")

Deeper query tactics (operators, stopping rule): `reference.md` → "Search strategy deep dive".

### Step 4: Deep-Read Key Sources

For the most promising URLs, fetch full content:

**With firecrawl:**
```
firecrawl_scrape(url: "<url>")
```

Exa's confirmed tool surface (`web_search_exa`, `get_code_context_exa`) has no general URL-crawl tool — for full-page reads when firecrawl isn't available, fall back to `WebFetch` (a deferred tool; load it via ToolSearch first) or `get_code_context_exa` for code-specific pages.

Read 3-5 key sources in full for depth. Do not rely only on search snippets.

### Step 5: Synthesize and Write Report

Fill `template.md` — copy it, replace every `[bracketed]` slot, delete its inline comments. See `examples/sample.md` for what a filled report looks like. Run `scripts/validate.sh <report>` before delivering to catch missing sections or leftover placeholders.

### Step 6: Deliver

- **Short topics**: Post the full report in chat
- **Long reports**: Post the executive summary + key takeaways, save full report to a file

Naming convention and the file-vs-chat threshold: `reference.md` → "Delivery format decision".

## Parallel Research with Subagents

For broad topics, use Claude Code's Task tool to parallelize:

```
Launch 3 research agents in parallel:
1. Agent 1: Research sub-questions 1-2
2. Agent 2: Research sub-questions 3-4
3. Agent 3: Research sub-question 5 + cross-cutting themes
```

Each agent searches, reads sources, and returns findings. The main session synthesizes into the final report. Splitting/dedup/merge details: `reference.md` → "Subagent parallelization pattern".

## Quality Rules

1. **Every claim needs a source.** No unsourced assertions.
2. **Cross-reference.** If only one source says it, flag it as unverified.
3. **Recency matters.** Prefer sources from the last 12 months.
4. **Acknowledge gaps.** If you couldn't find good info on a sub-question, say so.
5. **No hallucination.** If you don't know, say "insufficient data found."
6. **Separate fact from inference.** Label estimates, projections, and opinions clearly.

Rating the report's overall Confidence (High/Medium/Low) is a judgment call — use `reference.md` → "Confidence rating rubric" rather than guessing.

## Examples

```
"Research the current state of nuclear fusion energy"
"Deep dive into Rust vs Go for backend services in 2026"
"Research the best strategies for bootstrapping a SaaS business"
"What's happening with the US housing market right now?"
"Investigate the competitive landscape for AI code editors"
```
