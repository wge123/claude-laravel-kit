# Excalidraw Reference

Deeper material for constructing and troubleshooting diagrams. `SKILL.md` stays lean
and points here; `read_me` (the MCP tool) remains the live, authoritative schema —
this file is the offline cheat sheet plus decision aids `read_me` doesn't give you
(when to use which layout, failure modes, a validation checklist).

## Color palette

### Primary (strokes, arrows, data series)
| Name | Hex | Use |
|---|---|---|
| Blue | `#4a9eed` | Primary actions, links, series 1 |
| Amber | `#f59e0b` | Warnings, highlights, series 2 |
| Green | `#22c55e` | Success, positive, series 3 |
| Red | `#ef4444` | Errors, negative, series 4 |
| Purple | `#8b5cf6` | Accents, special, series 5 |
| Pink | `#ec4899` | Decorative, series 6 |
| Cyan | `#06b6d4` | Info, secondary, series 7 |
| Lime | `#84cc16` | Extra, series 8 |

### Pastel fills (shape backgrounds)
| Color | Hex | Good for |
|---|---|---|
| Light Blue | `#a5d8ff` | Input, sources, primary nodes |
| Light Green | `#b2f2bb` | Success, output, completed |
| Light Orange | `#ffd8a8` | Warning, pending, external |
| Light Purple | `#d0bfff` | Processing, middleware, special |
| Light Red | `#ffc9c9` | Error, critical, alerts |
| Light Yellow | `#fff3bf` | Notes, decisions, planning |
| Light Teal | `#c3fae8` | Storage, data, memory |
| Light Pink | `#eebefa` | Analytics, metrics |

### Background zones (layered diagrams; use `opacity: 30`)
| Color | Hex | Good for |
|---|---|---|
| Blue zone | `#dbe4ff` | UI / frontend layer |
| Purple zone | `#e5dbff` | Logic / agent layer |
| Green zone | `#d3f9d8` | Data / tool layer |

### Dark mode variants
Only if the user asked for dark theme. Draw a 10000x7500 dark-bg rectangle
(`#1e1e2e`) centered at the origin as the absolute first element, before any
`cameraUpdate`, so panning never reveals white edges.

| Role | Hex | Note |
|---|---|---|
| Primary text | `#e5e5e5` | Titles, body |
| Secondary text | `#a0a0a0` | Annotations |
| ~~Never~~ | `#555` or darker | Invisible on dark bg |
| Dark Blue fill | `#1e3a5f` | Primary nodes |
| Dark Green fill | `#1a4d2e` | Success, output |
| Dark Purple fill | `#2d1b69` | Processing, special |
| Dark Orange fill | `#5c3d1a` | Warning, pending |
| Dark Red fill | `#5c1a1a` | Error, critical |
| Dark Teal fill | `#1a4d4d` | Storage, data |

Strokes/arrows on dark: reuse the Primary palette (bright enough already), or
`#555555` for a subtle outline.

## Element field reference

| Type | Required fields | Notes |
|---|---|---|
| `rectangle` | `id,x,y,width,height` | `roundness:{type:3}` for rounded corners |
| `ellipse` | `id,x,y,width,height` | |
| `diamond` | `id,x,y,width,height` | decision nodes |
| `text` | `id,x,y,text,fontSize` | standalone only — titles/annotations. `x` is the LEFT edge |
| `arrow` | `id,x,y,width,height,points` | `points` are `[dx,dy]` offsets from `x,y` |
| `line` | `id,x,y,width,height,points` | freeform, no arrowheads |
| `cameraUpdate` | `width,height,x,y` | pseudo-element, no `id`, not drawn |
| `delete` | `ids` (comma string) | pseudo-element, removes by id, place after |
| `restoreCheckpoint` | `id` (checkpoint id) | must be array[0] when resuming |

Defaults you can skip: `strokeColor:"#1e1e1e"`, `backgroundColor:"transparent"`,
`fillStyle:"solid"`, `strokeWidth:2`, `roughness:1`, `opacity:100`. Canvas bg is white.

**Labeled shapes are preferred** over shape + separate text element — put
`"label":{"text":"...","fontSize":16}` directly on a rectangle/ellipse/diamond/arrow;
it auto-centers and the container auto-resizes. Saves tokens and avoids
label/shape misalignment.

**Standalone `text` positioning**: `x` is the left edge, not centered. Estimate
width as `text.length * fontSize * 0.5` to compute a centering offset. Don't
rely on `textAlign`/`width` for positioning — they only affect line wrapping.

**Arrow bindings**: `startBinding`/`endBinding` = `{"elementId":"<id>","fixedPoint":[fx,fy]}`.
Anchors: top `[0.5,0]`, bottom `[0.5,1]`, left `[0,0.5]`, right `[1,0.5]`.
`endArrowhead` ∈ `null | "arrow" | "bar" | "dot" | "triangle"` (also `startArrowhead`).

## Camera sizing (4:3 only)

| Preset | Size | Use | Min readable fontSize |
|---|---|---|---|
| S | 400x300 | close-up, 2-3 elements | 16 |
| M | 600x450 | one section of a diagram | 16 |
| L | 800x600 | **default** — standard full diagram | 16 |
| XL | 1200x900 | large overview | 18 |
| XXL | 1600x1200 | panorama / final overview of a complex diagram | 21 |

Font floor overall: 16 body/labels, 20 titles, 14 secondary annotations
(sparingly) — never below 14 anywhere. Minimum labeled-shape size: 120x60.
Gaps between elements: 20-30px. `cameraUpdate` must always precede the
content it frames, and always be non-empty-padded relative to content
(e.g. 500px-tall content → 800x600 camera, not 500x375).

## Drawing order

Array order = z-order (first = back, last = front) AND the streaming/animation
order the user watches draw in. Emit **progressively**: `zone → shape → its
label → its arrows → next shape`. Do not batch as "all shapes, then all text,
then all arrows" — it reads as a jump-cut instead of a build. Draw decorative
art (icons, mascots, flourishes) last, as a finishing touch, so it doesn't
distract from the structural content being explained.

## Diagram-type decision table

| User asks for... | Layout pattern |
|---|---|
| Flowchart / process | Top-to-bottom or left-to-right chain of labeled rectangles + diamonds for branches, arrows bound between them |
| Architecture / system diagram | Background zones (opacity 30) grouping related nodes by layer, labeled rectangles inside, cross-zone arrows for integration points |
| Sequence / protocol flow | One header box + dashed vertical "lifeline" per actor (see `read_me`'s sequence example), horizontal labeled arrows between lifelines at increasing y |
| Wireframe / UI sketch | Unfilled or lightly-filled rectangles matching real UI proportions, `text` for content, no arrows unless showing navigation |
| Decision tree | `diamond` per decision, two labeled arrows out (yes/no) to child nodes |
| Comparison / before-after | Two side-by-side zones or camera pans (camera 1 → state A, camera 2 → state B) |
| Data/state flow | Labeled arrows carrying the payload name (`label:{text:"ATP"}`), pastel-teal storage nodes for data-at-rest |

## Checkpoints and iteration

Every `create_view` response includes a `checkpointId`. To continue building on
a prior state (including edits the user made in fullscreen) without re-sending
everything: start the next `elements` array with
`{"type":"restoreCheckpoint","id":"<checkpointId>"}`, then append only the new
or changed elements. `save_checkpoint`/`read_checkpoint` persist a named state
across turns/sessions explicitly (distinct from the implicit checkpointId every
`create_view` call returns).

## Animation / transform-in-place

To animate rather than pan-and-build: draw elements, nudge the camera slightly,
`delete` the elements being replaced, then draw replacements at the same
coordinates with new ids. Never reuse a deleted id. Good for state-transition
diagrams (before/after), step-through processes, or lightweight motion (see
`read_me`'s pixel-snake example).

## Common mistakes (fail modes to check for before sending)

- **Camera == content bounding box, no padding** → truncated edges. Always pad.
- **Title not centered over the diagram below it** → centered over the canvas instead. Estimate diagram width, center the title over *that*, not x=0.
- **Long arrow label on a short arrow** (e.g. "tool input/result" on a 60px arrow) → text overflow. Shorten the label or widen the arrow.
- **Two elements with close y-coordinates overlap** → especially a node overlapping a zone's own label. Check bounding boxes before finalizing coordinates.
- **Non-4:3 camera dimensions** → distortion. Only use the five presets above.
- **fontSize below 14, or below 16 on body/label text** → unreadable at ~700px display width.
- **Emoji in any text field** → Excalidraw's font doesn't render them; they show as boxes.
- **Reusing an id after `delete`** → undefined behavior; always mint a fresh id.
- **All-shapes-then-all-arrows emission order** → z-order and streaming both suffer; interleave per the Drawing order section above.

## Tool reference

| Tool | Purpose | When |
|---|---|---|
| `read_me` | Live element/schema cheat sheet | Once per conversation, before the first `create_view` |
| `create_view` | Renders elements, returns a screenshot | Every draw/redraw |
| `save_checkpoint` | Persists canvas state under a name | User wants to resume this diagram in a future session |
| `read_checkpoint` | Restores a named checkpoint | Resuming a named saved state (distinct from the per-call `checkpointId`) |
| `export_to_excalidraw` | Writes a `.excalidraw` file | User wants to open/edit the diagram outside the chat |
