# Worked Example: Simple Approval Flowchart

**Prompt**: "Diagram a flowchart for how a purchase request gets approved: submit
request, check if under $500, auto-approve if yes, manager review if no, then
either approved or rejected."

**Approach**: single `L` (800x600) camera, no zones needed (it's a simple linear
flow with one branch). Rectangles for start/end states, a diamond for the
decision, labeled arrows for the yes/no branches. Drawn left-to-right, one
node+arrow at a time.

## Output (`elements` passed to `create_view`)

```json
[
  {"type":"cameraUpdate","width":800,"height":600,"x":0,"y":0},
  {"type":"text","id":"title","x":230,"y":20,"text":"Purchase Approval Flow","fontSize":24,"strokeColor":"#1e1e1e"},

  {"type":"rectangle","id":"n1","x":40,"y":250,"width":140,"height":70,"roundness":{"type":3},"backgroundColor":"#a5d8ff","fillStyle":"solid","strokeColor":"#4a9eed","label":{"text":"Submit Request","fontSize":16}},

  {"type":"diamond","id":"n2","x":230,"y":230,"width":160,"height":110,"backgroundColor":"#fff3bf","fillStyle":"solid","strokeColor":"#f59e0b","label":{"text":"Under $500?","fontSize":16}},
  {"type":"arrow","id":"a1","x":180,"y":285,"width":50,"height":0,"points":[[0,0],[50,0]],"strokeColor":"#1e1e1e","strokeWidth":2,"endArrowhead":"arrow","startBinding":{"elementId":"n1","fixedPoint":[1,0.5]},"endBinding":{"elementId":"n2","fixedPoint":[0,0.5]}},

  {"type":"rectangle","id":"n3","x":470,"y":120,"width":160,"height":70,"roundness":{"type":3},"backgroundColor":"#b2f2bb","fillStyle":"solid","strokeColor":"#22c55e","label":{"text":"Auto-Approved","fontSize":16}},
  {"type":"arrow","id":"a2","x":390,"y":260,"width":170,"height":-100,"points":[[0,0],[170,-100]],"strokeColor":"#22c55e","strokeWidth":2,"endArrowhead":"arrow","label":{"text":"yes","fontSize":14},"startBinding":{"elementId":"n2","fixedPoint":[1,0.35]},"endBinding":{"elementId":"n3","fixedPoint":[0,0.5]}},

  {"type":"rectangle","id":"n4","x":470,"y":330,"width":160,"height":70,"roundness":{"type":3},"backgroundColor":"#d0bfff","fillStyle":"solid","strokeColor":"#8b5cf6","label":{"text":"Manager Review","fontSize":16}},
  {"type":"arrow","id":"a3","x":390,"y":310,"width":170,"height":55,"points":[[0,0],[170,55]],"strokeColor":"#8b5cf6","strokeWidth":2,"endArrowhead":"arrow","label":{"text":"no","fontSize":14},"startBinding":{"elementId":"n2","fixedPoint":[1,0.65]},"endBinding":{"elementId":"n4","fixedPoint":[0,0.5]}},

  {"type":"rectangle","id":"n5","x":700,"y":330,"width":150,"height":60,"roundness":{"type":3},"backgroundColor":"#b2f2bb","fillStyle":"solid","strokeColor":"#22c55e","label":{"text":"Approved","fontSize":16}},
  {"type":"arrow","id":"a4","x":630,"y":355,"width":70,"height":10,"points":[[0,0],[70,10]],"strokeColor":"#22c55e","strokeWidth":2,"endArrowhead":"arrow","label":{"text":"approve","fontSize":14},"startBinding":{"elementId":"n4","fixedPoint":[1,0.4]},"endBinding":{"elementId":"n5","fixedPoint":[0,0.4]}},

  {"type":"rectangle","id":"n6","x":700,"y":420,"width":150,"height":60,"roundness":{"type":3},"backgroundColor":"#ffc9c9","fillStyle":"solid","strokeColor":"#ef4444","label":{"text":"Rejected","fontSize":16}},
  {"type":"arrow","id":"a5","x":630,"y":390,"width":70,"height":50,"points":[[0,0],[70,50]],"strokeColor":"#ef4444","strokeWidth":2,"endArrowhead":"arrow","label":{"text":"reject","fontSize":14},"startBinding":{"elementId":"n4","fixedPoint":[1,0.75]},"endBinding":{"elementId":"n6","fixedPoint":[0,0.4]}}
]
```

## Why this reads well

- Title centered roughly over the diagram's horizontal span, not the raw canvas.
- Decision diamond uses the "notes/decisions" pastel (`#fff3bf`) per the palette table.
- Both outcomes ("Approved") reuse the same success green as auto-approve, so color
  encodes meaning consistently rather than per-branch.
- Every arrow is bound (`startBinding`/`endBinding`) to its shapes by id, so the
  layout survives if a node's position is nudged later.
- Emission order in the array is node → its inbound arrow → next node, matching the
  "progressive" drawing-order rule in `reference.md` rather than all-shapes-then-all-arrows.
- Camera is a single default `L` (800x600) with padding around the 810px-wide
  content — no mid-diagram reframing needed for a diagram this small.
