---
name: excalidraw
description: Create hand-drawn style diagrams and visualizations using the Excalidraw MCP server. Use when the user asks for diagrams, flowcharts, architecture diagrams, wireframes, sketches, or any visual representation.
---

# Excalidraw Diagrams

Create hand-drawn style diagrams via the Excalidraw MCP server.

## Workflow

1. **First call `read_me`** (once per conversation) to load the live element format reference, color palettes, and coordinate tips
2. **Pick a layout pattern** — see `reference.md` § Diagram-type decision table, or start from `template.md`'s skeleton
3. **Then call `create_view`** with a JSON string of Excalidraw elements to render the diagram. For anything non-trivial, build the JSON in a scratch file first and run `scripts/validate.sh` against it before sending
4. Iterate on the returned screenshot; for bigger revisions, resume from the response's `checkpointId` (see `reference.md` § Checkpoints) instead of re-sending everything

## Tools

| Tool | Purpose |
|------|---------|
| `read_me` | Returns the Excalidraw element cheat sheet. Call this once before creating diagrams. |
| `create_view` | Renders a diagram from an `elements` JSON string. Returns a screenshot for iteration. |
| `save_checkpoint` | Saves the current canvas state so it can be resumed later. |
| `read_checkpoint` | Restores a previously saved canvas state checkpoint. |
| `export_to_excalidraw` | Exports the scene to a `.excalidraw` file. |

## Element basics

Elements are JSON objects. Common types: `rectangle`/`ellipse`/`diamond` (shapes,
prefer them with an inline `label` over a separate `text` element), `text`
(standalone titles/annotations only), `arrow`/`line` (connections — bind arrows
to shapes via `startBinding`/`endBinding`). Full field-by-field spec, the color
palette, camera sizing table, and dark-mode variants: `reference.md`.

## Bundled resources

| File | Read/run when |
|------|------|
| `template.md` | Starting a new diagram — copy the JSONC skeleton, fill placeholders, strip comments |
| `reference.md` | Need the full color palette, camera-size table, diagram-type decision table, or a failure-mode checklist beyond what `read_me` gives live |
| `examples/sample.md` | Want one concrete worked example (flowchart with a decision branch) before building your own |
| `scripts/validate.sh <file.json>` | Before sending a non-trivial `elements` array to `create_view` — catches malformed JSON, missing required fields, duplicate ids, non-4:3 cameras, sub-14 fonts, and emoji in text |

## Tips

- Keep diagrams clean: leave 20-30px padding between elements, 120x60 minimum for labeled shapes
- Drawing order matters for streaming: emit `zone → shape → its label → its arrows → next shape`, not all-shapes-then-all-arrows
- After `create_view`, you'll get a screenshot back — use it to iterate and fix layout issues
- The user can edit the diagram interactively in fullscreen mode and export to excalidraw.com
- Never use emoji in `text`/`label.text` — Excalidraw's font doesn't render them
