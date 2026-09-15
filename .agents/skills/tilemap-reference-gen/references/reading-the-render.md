# Reading the Render — From AI Image to Cell-Precise Mapping Table

The render is truth for LAYOUT ONLY. This reference is the measurement
procedure and its known traps.

## Contents
- Step 1: choose map size and anchor the grid
- Step 2: overlay and iterate
- Step 3: transcribe landmarks
- Pitfall table (the AI scale lies)
- Worked example

## Step 1: choose map size and anchor the grid

Pick cells from GAMEPLAY, not from the render:
- city district: 40x25 cells at 48px (= 1920x1200px) is a good walkable zone
- interior: exact room size, e.g. 13x9

The render's aspect will not match exactly — you are MAPPING the render
onto your grid, not tracing it. Anchor the grid to the render's most
constrained feature (usually the main street): that feature must land on
whole cells, everything else adapts.

## Step 2: overlay and iterate

Crop non-map chrome (asset strips, legends) off first, and resize the
render to cols*tile x rows*tile for a 1:1 cell mapping:

```bash
python3 scripts/grid_overlay.py render.png ov.png --cols 40 --rows 25 \
    --crop 0,0,1254,816
```

Check the overlay for the three classic mismatches:
- main street width is 1.3 or 2.7 cells → adjust cols/rows, or accept a
  reinterpretation (see pitfall table)
- a landmark straddles a cell boundary → shift the implied origin by
  editing --origin-col/--origin-row on a zoom, or nudge map size
- render features you cannot build (angled roads, roundabouts) → simplify
  to the nearest rect; note the simplification in the mapping table

Zoom into dense areas to read coordinates:

```bash
python3 scripts/grid_overlay.py render.png zoom.png --cols 40 --rows 25 \
    --zoom 0,300,800,900 --scale 3 --origin-col 0 --origin-row 6
```

(--zoom takes a PIXEL rect x1,y1,x2,y2 on the (cropped) render, magnifies
it --scale x; --origin-col/--origin-row tell the overlay which cell the
zoom's top-left corner corresponds to. Zoom mode labels every cell; full-
map mode labels only rulers/major lines so the art stays readable.)

## Step 3: transcribe landmarks

Produce the mapping table as integer cells only:

| what | cells (c,r,w,h) | notes |
|------|-----------------|-------|
| ground fill | 0,0,40,25 grass | base |
| main street E-W | 0,11,40,4 asphalt | render street ≈3.2 cells -> 4, widen sidewalk |
| konbini footprint | 2,7,2,3 | deco stamp, collision same rect |
| crosswalk | 18,11,2,4 zebra_h | at intersection |
| door: konbini | object at cell 3,9 | type door, to=konbini_int |
| spawn: west | object at cell 0,12 | type spawn |
| npc: old_lady | object at cell 9,15 | 1 cell, NOT inside a collision rect |

Rules:
- every landmark gets BOTH a deco stamp rect AND a collision rect (usually
  the same rect for buildings; footprint-only for tall objects)
- doors/spawns/npcs are 1-cell objects; spawn cells must not touch any
  collision rect (instant zone-bounce bug)
- never transcribe fractional cells — reinterpret instead

## Pitfall table — the AI scale lies

| Render shows | Reality check | Do this |
|--------------|---------------|---------|
| street 1.3 cells wide | cells are indivisible | make it 2 cells, take width from sidewalks |
| building 2.7 cells tall | roof vs footprint confusion | stamp 3 cells, collision on bottom 2 only |
| 8 shops on one block | too dense for 48px cells | keep 3-4, enlarge each; drop the rest |
| angled/diagonal road | orthogonal engine | replace with an L bend or delete |
| huge park, tiny station | AI plays favorites | rebalance deliberately; gameplay > fidelity |
| crosswalk mid-block | AI decorates | move crosswalks to intersections only |
| person/car 0.4 cell | unbuildable | flatfill it away, do not build it |
| asset-legend strip below the map | not part of the layout | --crop it off BEFORE measuring anything |
| car removed, lane dashes gone with it | median fill erases markings | repaint the dash rhythm after flatfill |

## Worked example

Render: 1536x1024 city image. Main street runs E-W across the middle,
roughly y 560..690 (≈130px). Chosen map: 40x25 @48px → render cell ≈
38.4x40.96 px (non-square cells are FINE for measuring — you map to
integer cells).

1. Street 130px tall ≈ 3.2 cells → assign rows 11-14 (4 rows) including
   sidewalks; roadway 2 rows, sidewalk 1 row each side.
2. Konbini render rect ≈ (60,420)-(180,560)px → ≈3.1x3.4 cells → stamp
   2x3 at (2,7); same rect as collision.
3. Car at ≈(320,600)-(420,650) → inside roadway; flatfill it.
4. Transcribe per the table above; feed to build_tilemap.py.
