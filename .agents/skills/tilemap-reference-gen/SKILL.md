---
name: tilemap-reference-gen
description: >
  Generate AI isometric and top-down map renders that work as LAYOUT REFERENCES for
  building 2D tile maps — and measure/annotate them for mapping. Use when
  the user wants a city/town/dungeon/interior map image from Midjourney,
  DALL-E, Stable Diffusion etc. to serve as the blueprint for a Tiled/Flame/
  Bonfire/Unity/Godot tilemap. Triggers: "generate a map reference",
  "prompt for a top-down city map", "make a town layout", "turn this AI map
  into coordinates", "overlay a grid on this map", "remove cars/text from
  this map render". Handles the core truth: an AI map render is a REFERENCE
  for layout, not a tile source — streets must be empty, landmarks
  consistent, and everything is measured in grid cells before building.
  Do NOT use for: extracting object sprites from sheets
  (tile-object-extractor), character spritesheets (pixel-spritesheet-gen),
  or slicing hand-made grid-perfect tilesets.
---

# Tilemap Reference Generation

Prompt engineering for top-down map renders that are usable as layout
blueprints, plus tools to measure them (grid overlay) and clean them
(remove cars/text by flat-filling) before you translate them into a Tiled
map.

Core truth: **the render answers WHERE things go, never WHAT tiles look
like. Base tiles come from procedural generation; objects come from
extraction.**

## Isometric layout references

For Chaos Kitchen use a parallel 2:1 diamond view. Request a rear corner at the top, short front rails, upper-left lighting and an unobstructed walkable aisle around stations. Record each fixture by the cell under its feet. A tall object's silhouette may cross several cells.

To recover coordinates from a reference, locate the rear tip of cell (0,0) and measure the horizontal width of one diamond. For example, run the bundled overlay on an unscaled 16 by 10 board with a 64-pixel footprint:

```sh
python3 scripts/diamond_overlay.py reference.png annotated.png --origin 320 32 --tile-width 64 --cols 16 --rows 10
```

Check the opposite corner against the grid and adjust the reference or its measured origin if the edges drift. Write gameplay layouts as ASCII rows in logical column and row order. Use the directly-overhead workflow below for orthogonal projects.

## Bundled resources

- `scripts/grid_overlay.py` — draw a numbered cell grid (col,row labels)
  over a render, with optional zoom into a sub-region. This is how you read
  coordinates for collisions/doors/spawns off an AI render. Tested.
- `scripts/flatfill.py` — erase unwanted render artifacts (cars, people,
  text) by filling rects with the surrounding street texture (median ring +
  noise). Tested.
- `references/prompt-playbook.md` — copy-paste prompts per zone type
  (city, station plaza, shop street, interior) with the clauses that keep
  streets empty and landmarks consistent, plus per-generator notes.
- `references/reading-the-render.md` — how to go from render to a cell-
  precise mapping table: estimating the grid, measuring landmarks, the
  measurement pitfalls (perspective drift, non-square cells, AI scale
  lies).

## Workflow

### 1. Generate the reference render
Use `references/prompt-playbook.md`. Non-negotiable clauses:
- "top-down orthographic view, directly overhead" (kills perspective)
- "empty streets, no people, no cars, no text, no signs with letters"
- "flat even lighting, no shadows" (shadows read as objects)
- one district per render; interiors rendered separately
Regenerate if streets aren't empty — flatfill can fix 2-3 cars, not a
traffic jam.

### 2. Crop to the map area, then pick the cell grid
AI renders routinely carry non-map chrome (asset strips, legends, title
bars) — CROP IT OFF FIRST; every pixel rect you measure afterwards
(--zoom, --rect) refers to the cropped image:
```bash
python3 scripts/grid_overlay.py render.png overlay.png --cols 40 --rows 25 \
    --crop 0,0,1254,816
```
Decide map size in cells (e.g. 40x25 at 48px). For a 1:1 cell mapping,
resize the cropped render to cols*tile x rows*tile (e.g. 1920x1200)
BEFORE overlaying; the script then draws one grid cell per game cell.
Full-map overlays are sparsely labeled (rulers + major lines) for
readability; zooms magnify and label every cell:
```bash
python3 scripts/grid_overlay.py resized.png zoom.png --cols 40 --rows 25 \
    --zoom 384,256,768,544 --scale 3 --origin-col 12 --origin-row 8
```
If a "street" in the render is 1.3 cells wide, you must reinterpret — see
`references/reading-the-render.md` (AI scale lies).

### 3. Clean artifacts you can't build around
```bash
python3 scripts/flatfill.py clean_area.png clean.png --rect 320,600,420,650 \
    --rect 900,200,1010,260
```
Verify: zero artifact pixels remain inside the rects (the tool prints a
check). After filling, inspect road markings that crossed the rect —
median fill erases them; repaint the dash/zebra rhythm (or place rect
edges between dashes when possible). Anything bigger than ~15% of the
map: reprompt instead.

### 4. Transcribe to a mapping table
From the overlay, write the layout spec: ground fills, street rects,
landmark cells, collision rects, door/spawn/npc cells. Feed that table to
your map builder (tile-object-extractor's build_tilemap.py consumes exactly
this shape).

## Quality bar
- Render: orthographic, empty streets, no legible text, flat lighting.
- Grid overlay: every landmark fully inside its intended cells.
- Cleaned render: no artifact pixels inside filled rects.
- Mapping table: every rect in integer cells; nothing "approximately"
  placed.
