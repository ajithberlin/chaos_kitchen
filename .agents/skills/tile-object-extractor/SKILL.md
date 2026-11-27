---
name: tile-object-extractor
description: >
  Full pipeline from AI-generated object/prop sheets to a playable Tiled
  tilemap on a 2:1 isometric or 32x32 top-down grid: extract objects (buildings,
  vending machines, traffic lights) from alpha-zero or flat-key AI sheets into
  bottom-anchored 32px cells, generate seamless procedural base tiles with
  variations + transitions (asphalt/sidewalk/road/rails/grass/water/sand),
  pack a power-of-two Tiled-compatible tileset with gid map, validate & rank
  every asset against best practices, and assemble a Tiled v1.10 JSON map
  from a compact layout spec. Use when the user has AI prop sheets and wants
  game-ready map tiles, or a .json tilemap for Flame/Bonfire, Unity, Godot.
  Triggers: "extract objects from this sheet", "cut out the buildings",
  "make tiles from this image", "pack a tileset", "build a Tiled map",
  "create the tilemap json", "validate my tiles", "rank these assets".
  Encodes both the Bonfire/Tiled conventions that prevent shipped bugs
  (hidden deco layer, untyped collision rects, bare-filename tileset paths,
  bottom-anchor) and the 2D top-down asset best practices (32x32 grid,
  integer scaling, clean silhouettes, restricted palette, seamless tiles,
  variations, transitions, power-of-two PNG atlases).
  Do NOT use for: character spritesheets (pixel-spritesheet-gen /
  pixel-game-asset-prep) or generating map layout references
  (tilemap-reference-gen).
---

# Tile Object Extractor

AI prop sheets → extracted objects → procedural base tiles → tileset →
validation → Tiled JSON map. Five tested scripts, one pipeline.

Core truth: **AI renders give you OBJECTS; the ground comes from procedural
tiles; the map is assembled, never sliced.**

Grid standard: **32×32** base cells (modern top-down). Author at native pixel
size and let the engine integer-scale (2×/4×/8×) — never author at 4K, never
fractional-scale. See `references/asset-best-practices.md`.

## Isometric object sheets

Request one consistent 2:1 camera and identical upper-left lighting across the sheet. Extract each object with its complete base visible. Measure the centre of the footprint independently of the image bounding box. Use that centre to place each object in a 64×64 transparent frame at (32,48) for Chaos Kitchen. Check the contact point across every animated frame. The project tileset-asset-extender documents the runtime atlas and preview generator. Use the square-cell packing workflow below for top-down sheets.

## Bundled resources

- `scripts/extract_objects.py` — crop a region from an AI sheet, use a
  genuine alpha == 0 mask when available, or key an opaque green/magenta/dark
  fallback (color-distance + largest connected component), then
  bottom-anchor the object into a cols x rows block of 32px transparent
  cells. NEAREST resize, binary alpha (crisp silhouettes). Tested.
- `scripts/extract_from_alpha.py` — same output contract as
  `extract_objects.py` (NEAREST resize, binary alpha, bottom-anchor +
  h-center into cols x rows 32px cells) but for sheets that **already have
  a genuine transparent RGBA background** (no dark bg to key out — check:
  gap/corner pixels have alpha == 0, not an opaque dark color). Masks directly
  off the alpha channel instead of color-distance keying. Optional
  `--degreen` strips a translucent green grid-line overlay some generators
  bake in along tile boundaries (only enable if you spot that artifact on a
  gray-background spot-check — it can false-positive on legit translucent
  green content like glass). Tested.
- `scripts/procedural_tiles.py` — seamless 32px base tiles: asphalt,
  sidewalk, curb, road_h/v, zebra, rail_h/v, grass, water, sand. Restricted
  desaturated palette; `--variants N` for 2–5 center-tile variations;
  grass↔sand / sand↔water transition tiles with rotations. Tested.
- `scripts/pack_tileset.py` — shelf-pack all cell-aligned PNGs into one
  16-column tileset PNG + gid map JSON, padded to a **power-of-two** atlas
  (`--pow2`, default; `--no-pow2` to keep tight). Tested.
- `scripts/validate_assets.py` — grade & RANK every PNG (grid, PNG format,
  binary alpha, palette budget, silhouette clarity, power-of-two atlas);
  prints a worst→best scorecard + optional JSON report; exits non-zero
  below `--min-score` (CI gate). Tested.
- `scripts/build_tilemap.py` — layout spec JSON → Tiled v1.10 map JSON
  with ground/streets/deco tile layers + collisions + objects, encoding
  every Bonfire convention. Tested.
- `references/asset-best-practices.md` — the 32×32 top-down best practices
  (grid, art direction, tileset construction, exporting) and how the scripts
  + validator enforce them.
- `references/extraction-recipes.md` — per-object-type extraction guidance
  (buildings, thin poles, furniture, tricky alphas), spec-table writing,
  and when to give up on an object.
- `references/tiled-conventions.md` — the Tiled/Bonfire rules this pipeline
  enforces and WHY (double-collision bug, hidden deco layer, path-layout
  bug, multi-cell gid math, spawn/door placement rules).

## Workflow

### 1. Extract objects from the AI sheet
First inspect the PNG mode and a corner/gap pixel. **Already alpha == 0
(genuine transparent PNG)** → use `extract_from_alpha.py` (direct alpha
mask, no keying needed) or let `extract_objects.py` auto-select its direct
alpha path. **Opaque input** → it must use one flat fallback key, preferably
chroma green `#00FF00` or magenta `#FF00FF`; pass that sampled/explicit color
to `extract_objects.py` with `--bg`. For a standalone cleanup before
extraction, run:

```bash
python3 skills/pixel-spritesheet-gen/scripts/clear_background.py raw.png clean.png --key 0,255,0
# or: --key 255,0,255 for magenta
```

Never convert an RGBA source to RGB before deciding which branch applies;
chroma-keying a real transparent background can delete translucent object
edges.

Identify each object's pixel rect and how many cells it should occupy
(w x h in 32px cells — a konbini is 2x3, a vending machine 1x2):
```bash
# dark-background sheet:
python3 scripts/extract_objects.py sheet.png --out-dir tiles/obj/ \
    --bg 13,28,35 --tol 45 \
    --spec konbini,14,42,115,163,2,3 --spec vending_red,1220,736,1258,806,1,2

# already-transparent sheet:
python3 scripts/extract_from_alpha.py sheet.png --out-dir tiles/obj/ \
    --spec konbini,14,42,115,163,2,3 --spec vending_red,1220,736,1258,806,1,2
```
(--bg: sample the sheet's corner color; omit to auto-sample. --tol 30-60.
Resizing is NEAREST with binary alpha — crisp pixel-art edges, never soft
fringes. Small-but-clean sources: `--allow-upscale 2` for integer NEAREST
upscaling. `extract_from_alpha.py` also supports `--degreen` if the sheet
has a faint grid-line overlay wash along tile boundaries.) Spot-check
every output on a gray background — see `references/extraction-recipes.md`
for failure modes (merged neighbors, lost thin parts, keyed-out windows).

**Write `EXTRACTION_NOTES.md` next to the outputs** — every spec whose
rect deviates from the hint/expected location and WHY (e.g. "hint rect
actually contained the bookstore facade; used the vending machine at
(x,y)-(x2,y2) instead"), the `--bg`/`--tol` used, any upscaling, and any
accepted artifacts. Undocumented substitutions are unrecoverable.

### 2. Generate base tiles
```bash
python3 scripts/procedural_tiles.py --out-dir tiles/base/ --seed 7 --variants 3
```
These replace the render's streets/ground — never cut base tiles from an
AI render (cars, shadows, text make them untileable). `--variants 2-5`
breaks visible grid repetition on large fields; transition tiles soften
material boundaries (grass↔sand, sand↔water). Palette is intentionally
desaturated so vibrant objects/characters pop (best-practices.md).

### 3. Pack the tileset
```bash
mkdir -p tiles/all && cp tiles/base/*.png tiles/obj/*.png tiles/all/
python3 scripts/pack_tileset.py --in-dir tiles/all/ \
    --out tileset.png --map gid_map.json --cols 16
```
Output atlas is padded to a power-of-two (e.g. 512×256) for GPU memory
compression. `--no-pow2` keeps a tight pack if you don't need it.

### 4. Validate & rank the assets
```bash
python3 scripts/validate_assets.py --in-dir tiles/all/ \
    --atlas tileset.png --report asset_report.json --min-score 80
```
Prints a worst→best scorecard with per-asset notes (off-grid dims, soft
alpha fringe, muddy palette, split silhouette, non-pow2 atlas) and fails
(exit 1) if anything is below `--min-score`. Fix or re-extract flagged
assets before shipping. Rubric + weights: `references/asset-best-practices.md`.

### 5. Build the map
Write a layout spec (from your mapping table — see tilemap-reference-gen)
and build:
```bash
python3 scripts/build_tilemap.py --layout city_layout.json \
    --gid-map gid_map.json --tileset-image tileset.png --out city.json
```
Layout spec shape (fills / stamps / collisions / objects) is documented at
the top of build_tilemap.py and in `references/tiled-conventions.md`.

### 6. Ship it right
Read `references/tiled-conventions.md` before wiring into the engine:
tileset PNG and map JSON in the SAME directory, deco layer hidden,
collision objects untyped, spawns clear of door sensors. Configure the
engine for integer scaling + a pixel-perfect camera (best-practices.md).

## Quality bar
- 32×32 grid throughout; every asset's dims a multiple of the cell; final
  atlas is a power-of-two PNG.
- Every extracted object: clean BINARY alpha (no bg halo, no soft fringe),
  ONE dominant silhouette, bottom-anchored, feet in the bottom cell;
  upscaled only via integer NEAREST factors.
- Base tiles: seamless, restricted desaturated palette, 2–5 variations for
  repeating materials, transition tiles where materials meet.
- `validate_assets.py` run: every asset ≥ your `--min-score`; flagged
  assets fixed or documented.
- `EXTRACTION_NOTES.md` documents every rect substitution, tolerance, and
  upscale decision.
- Tileset: all slots cell-aligned; gid map matches the PNG exactly.
- Map JSON: valid JSON; deco `visible:false`; every collision object
  `type:""`; tileset image a bare filename; object ids unique across all
  groups; renders with all stamps whole.
