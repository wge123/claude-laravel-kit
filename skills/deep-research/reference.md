# Deep Research — Reference

Deeper detail that would bloat SKILL.md. Read this when you hit one of the situations below;
the day-to-day workflow lives in SKILL.md alone.

## MCP tool parameters

**firecrawl**
- `firecrawl_search(query, limit?, tbs?, sources?)` — `tbs` is Google-style time filter (`qdr:d`/`qdr:w`/`qdr:m`/`qdr:y`) for recency-constrained queries; `sources` can restrict to `news`/`web`/`images` on servers that support it.
- `firecrawl_scrape(url, formats?, onlyMainContent?)` — default `onlyMainContent: true` strips nav/ads; set `false` only if you need boilerplate (e.g. checking a page's full nav for related links).
- `firecrawl_crawl(url, limit?, maxDepth?)` — expensive; only use when you need an entire site's docs/blog (e.g. "research everything in vendor X's changelog"), not for single-page reads.

**exa**
- `web_search_exa(query, numResults?)` — confirmed surface. No `startPublishedDate`/`category` filters are guaranteed present; don't assume flags beyond `query`/`numResults` without checking the live tool schema first (`ToolSearch` or the tool list).
- `get_code_context_exa` — for code/API-doc-shaped pages (library docs, GitHub READMEs), not general articles.
- No general URL-crawl tool on the confirmed exa surface — fall back to `WebFetch` for full-page reads when firecrawl isn't configured.

**WebFetch fallback**
- Deferred tool — `ToolSearch("select:WebFetch")` before first use in a session.
- One URL at a time, no crawl/recursion. Use for the 3-5 deep-read sources in Step 4 when firecrawl is unavailable.

## Search strategy deep dive

- **Keyword variation**: for each sub-question, run (a) the direct question phrasing, (b) a keyword-dense variant stripped of stopwords, (c) a variant naming a specific entity/product/year if the topic has one. Three angles catch different indexing.
- **News vs. general split**: run one query aimed at recent developments ("2026", "latest", "announcement") and one aimed at foundational/explainer content. A topic report that's all news lacks grounding; all-explainer misses what changed recently.
- **Operators that help**: `site:` to pin a domain (e.g. a vendor's own docs or a regulator's site), quoted exact phrases for named studies/reports, `-` to exclude a recurring irrelevant sense of an ambiguous term.
- **Stopping rule**: stop adding queries for a sub-question once two consecutive new queries return sources you've already seen. That's saturation, not laziness.

## Source quality tiers

Use this order when choosing which 3-5 sources to deep-read (Step 4) and when two sources conflict:

| Tier | Examples | Weight |
|---|---|---|
| 1 | Primary sources: official docs, regulatory filings, peer-reviewed papers, company's own announcements | Highest — treat as ground truth absent contradiction |
| 2 | Reputable news orgs, established trade press, analyst firms (Gartner/Forrester-type) | High — good for synthesis and trend claims |
| 3 | Individual expert blogs/newsletters with track record, conference talks | Medium — good for informed opinion, label as opinion |
| 4 | Aggregators, SEO content farms, unverified forums/social posts | Low — only use to spot a lead, then verify via a higher tier; never cite alone for a factual claim |

When a Tier 4 source is the *only* one making a claim, it goes in the report as "unverified" (see Quality Rules in SKILL.md), not as fact.

## Confidence rating rubric

| Rating | Criteria |
|---|---|
| **High** | Every major claim has 3+ independent Tier 1-2 sources that agree; no unresolved conflicts; topic has active recent coverage |
| **Medium** | Claims have 1-2 sources each, or sources are Tier 2-3 mixed, or some data is >12 months old, or minor conflicts exist and are noted |
| **Low** | Sparse coverage, mostly Tier 3-4, single-source claims throughout, or active unresolved conflicts between sources |

Rate the *report as a whole* using its weakest major section — don't average away a genuinely thin sub-question.

## Failure modes and recovery

- **No MCP tool configured at all**: tell the user up front before starting ("firecrawl and exa both look unavailable — I can try WebFetch + WebSearch as a fallback, coverage will be thinner"). Don't silently produce a low-effort report.
- **Zero/low-quality results for a sub-question**: don't pad with tangential sources. State it plainly in that section ("Insufficient data found on [angle]") and reflect it in Methodology + overall Confidence rating.
- **Conflicting sources**: report both positions, cite both, and say which is better-supported (tier, recency, corroboration count) rather than picking silently.
- **Paywalled/blocked content**: note it ("paywalled, cited via secondary summary") rather than fabricating the content. A citation to a paywalled Tier-1 source is still fine — you just can't quote deep detail from it.
- **Rate limits mid-run**: finish sub-questions already in flight, switch to the other MCP (firecrawl↔exa) or WebFetch for the remainder, note the tool switch in Methodology.
- **Topic is time-sensitive and sources disagree by date**: prefer the most recent Tier 1-2 source; note the supersession explicitly ("X was true as of [old date]; as of [new date], Y — see [source]").
- **Non-English sources are the best available**: use them, note the language in the Sources list, and flag translation as a confidence factor if the claim is load-bearing.

## Subagent parallelization pattern

For 3+ sub-questions or a topic explicitly described as "broad":

1. Split sub-questions across agents by theme, not by source count — each agent should own one coherent chunk it can write a self-contained findings block for.
2. Give each agent the same Quality Rules (SKILL.md) and Source Quality Tiers table above — don't let quality bar drift between agents.
3. Have each agent return findings as `theme → [{claim, source title, url, tier}]`, not prose — makes merging and dedup mechanical.
4. Main session dedups sources across agents' returns (same URL surfacing in two agents' findings = corroboration, not two Sources entries) before assembling the final report from template.md.
5. Cap at 3-4 parallel agents; more than that produces overlapping searches with little marginal coverage for typical topics.

## Delivery format decision

- **Short topics** (single narrow question, <10 sources): full report in chat, no file.
- **Long reports** (broad topic, 15+ sources, multiple themes): post Executive Summary + Key Takeaways in chat, write the full report to a file. If the user's project has an obvious place for research output (e.g. a `research/` or `docs/` dir), use it; otherwise use the scratchpad. Suggested filename: `<topic-slug>-research-<YYYY-MM-DD>.md`.
