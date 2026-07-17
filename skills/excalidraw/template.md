# Diagram Scene Template

A fill-in skeleton for the `elements` JSON string passed to `create_view`. Copy the
skeleton, delete the comment lines (JSON has no comments — strip them before sending),
fill the placeholders, and repeat the shape block for every node in your diagram.

Comments below explain what goes in each slot. Full field reference: `reference.md`.

```jsonc
[
  // --- OPTIONAL: dark background, ONLY if the user asked for dark mode.
  // Must be the very first element, 10x the camera size, so panning never
  // reveals white edges. Skip this block entirely for light mode.
  {
    "type": "rectangle", "id": "darkbg",
    "x": -4000, "y": -3000, "width": 10000, "height": 7500,
    "backgroundColor": "#1e1e2e", "fillStyle": "solid",
    "strokeColor": "transparent", "strokeWidth": 0
  },

  // --- REQUIRED: first drawn element. Pick a preset (4:3 ratio only):
  // S 400x300 (close-up, 2-3 elements) | M 600x450 (a section)
  // L 800x600 (DEFAULT, standard diagram) | XL 1200x900 (font >=18) | XXL 1600x1200 (font >=21)
  // x,y = top-left of the visible area in scene coordinates. Leave padding —
  // don't size the camera to exactly match your content's bounding box.
  { "type": "cameraUpdate", "width": <CAMERA_W>, "height": <CAMERA_H>, "x": <CAM_X>, "y": <CAM_Y> },

  // --- OPTIONAL: title, if the diagram needs one. Standalone text, not a
  // shape label. fontSize >= 20 for titles. x is the LEFT edge — to center
  // over content of width W at cx, set x = cx - (text.length * fontSize * 0.5) / 2.
  { "type": "text", "id": "title", "x": <X>, "y": <Y>, "text": "<TITLE_TEXT>", "fontSize": 24 },

  // --- OPTIONAL: background zone, for layered/grouped diagrams (e.g. "frontend
  // layer", "data layer"). Use a *_zone color at opacity 30, drawn before its contents.
  {
    "type": "rectangle", "id": "<zone_id>",
    "x": <X>, "y": <Y>, "width": <W>, "height": <H>,
    "backgroundColor": "<ZONE_HEX e.g. #dbe4ff>", "fillStyle": "solid",
    "strokeColor": "<matching darker hex>", "strokeWidth": 1, "opacity": 30
  },

  // ================================================================
  // REPEAT this block for each node in the diagram (rename ids: n1, n2, ...).
  // Minimum size 120x60 for labeled shapes. Leave 20-30px gaps between nodes.
  // Swap "rectangle" for "ellipse" (start/end) or "diamond" (decision) as needed.
  {
    "type": "rectangle", "id": "<node_id>",
    "x": <X>, "y": <Y>, "width": <W>, "height": <H>,
    "roundness": { "type": 3 },
    "backgroundColor": "<PASTEL_FILL e.g. #a5d8ff>", "fillStyle": "solid",
    "strokeColor": "<PRIMARY_STROKE e.g. #4a9eed>",
    "label": { "text": "<NODE_LABEL>", "fontSize": 16 }
  },

  // --- Arrow connecting the previous node to the next one. Bind both ends
  // by id so the arrow stays attached if a shape moves. fixedPoint anchors:
  // top=[0.5,0] bottom=[0.5,1] left=[0,0.5] right=[1,0.5].
  // Omit "label" if the connection is self-explanatory.
  {
    "type": "arrow", "id": "<arrow_id>",
    "x": <X>, "y": <Y>, "width": <DX>, "height": <DY>,
    "points": [[0, 0], [<DX>, <DY>]],
    "endArrowhead": "arrow",
    "startBinding": { "elementId": "<node_id>", "fixedPoint": [1, 0.5] },
    "endBinding": { "elementId": "<next_node_id>", "fixedPoint": [0, 0.5] },
    "label": { "text": "<EDGE_LABEL, optional>", "fontSize": 14 }
  },
  // ================================================================
  // ... repeat node+arrow block for the rest of the flow ...

  // --- OPTIONAL: reframe the camera to a wider preset once all elements are
  // drawn, so the final view shows the whole diagram with padding.
  { "type": "cameraUpdate", "width": <FINAL_CAMERA_W>, "height": <FINAL_CAMERA_H>, "x": <X>, "y": <Y> }
]
```

## Fill-in checklist

- [ ] Chose a camera preset that fits the node count (see `reference.md` § Camera sizing)
- [ ] Every element has a unique `id` — never reuse an id, even after a `delete`
- [ ] Drawing order is progressive: `zone → shape → its label → its arrows → next shape` (not all-shapes-then-all-arrows)
- [ ] `fontSize` >= 16 for labels/body text, >= 20 for titles, never below 14
- [ ] Colors pulled from the palette in `reference.md` § Color palette, not invented hexes
- [ ] No emoji in any `text`/`label.text` — Excalidraw's font doesn't render them
- [ ] Arrows bound with `startBinding`/`endBinding` where the connection is structural (not just visually adjacent)
- [ ] Camera dimensions are an exact 4:3 preset (400x300 / 600x450 / 800x600 / 1200x900 / 1600x1200)
- [ ] Stripped all `//` comments before sending — this file is JSONC for readability, `create_view` needs strict JSON

## Not applicable here

`read_me` (the MCP tool, called once per conversation) is the live, authoritative
version of this schema — it may add fields or examples over time. This template is
the offline fill-in skeleton for day-to-day construction; if the two ever disagree,
trust `read_me`'s output for that session.
