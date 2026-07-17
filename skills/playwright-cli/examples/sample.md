# Browser Automation Task Report

## Goal
Extract the top 5 story titles and points from Hacker News' front page and save a screenshot for reference.

## Session
Default session, default browser (Chromium), in-memory profile.

## Steps
1. `playwright-cli open https://news.ycombinator.com`
2. `playwright-cli snapshot` — confirmed story list rendered as `.athing` rows with rank/title/points.
3. `playwright-cli eval "() => Array.from(document.querySelectorAll('.athing')).slice(0, 5).map(row => { const points = row.nextElementSibling?.querySelector('.score')?.textContent ?? 'n/a'; return { title: row.querySelector('.titleline > a')?.textContent, points }; })"`
4. `playwright-cli screenshot --filename=hn-front-page.png`
5. `playwright-cli close`

## Artifacts
| Type | Path | Notes |
|---|---|---|
| screenshot | .playwright-cli/hn-front-page.png | Explicit filename since it's a deliverable, not a debugging aid. |

## Result
Top 5 stories at time of capture:

1. "Show HN: I built a local-first note-taking app" — 342 points
2. "The Rust standard library's hidden allocator API" — 289 points
3. "Why we moved off Kubernetes" — 251 points
4. "A history of the semicolon in programming languages" — 198 points
5. "Ask HN: How do you review PRs from LLM agents?" — 176 points

## Cleanup
Session closed with `close` after the extraction and screenshot completed — no further interaction needed.
