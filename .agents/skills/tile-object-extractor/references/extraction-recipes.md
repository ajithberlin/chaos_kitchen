# Extraction Recipes — Getting Clean Objects Off AI Sheets

`extract_objects.py` / `extract_from_alpha.py` are deterministic; the craft
is in the spec table and the tolerance (or, for alpha-based extraction,
just the crop rects — there's no tolerance to tune). Diagnose by looking
at the output on a gray background.

## Contents
- Which extraction script to use
- Spec table rules
- Tolerance tuning
- Recipes by object type
- Failure modes -> fixes
- When to give up on an object

## Which extraction script to use

Sample a corner/gap pixel on the sheet first:
- **Opaque dark color** (typical AI render bg) → `extract_objects.py`,
  color-distance chroma-key (`--bg`, `--tol`).
- **alpha == 0** (genuine transparent PNG, e.g. sheets exported with a
  transparent canvas) → `extract_from_alpha.py`, masks directly off the
  alpha channel — no `--bg`/`--tol` needed, and chroma-keying a real
  transparent bg is the wrong tool (it can key out translucent object
  edges instead of leaving them alone).

Watch for a **baked-in grid-line overlay**: some generators draw a faint
translucent wash (often green) along the intended tile boundaries. If a
gray-background spot-check shows a thin colored fringe on every object
edge that lines up with a grid, re-run `extract_from_alpha.py` with
`--degreen` (strips it via a color heuristic: alpha<240, one channel much
higher than the other two, which is unlikely on the sheet's real art).
Only enable it if you actually see the artifact — it can false-positive on
legitimate translucent colored content (glass, effects). Known residual
limitation: pixels where the overlay sat over fully OPAQUE art keep a
faint color tint even after `--degreen` (only alpha is corrected, not
color) — cosmetic only, document it in EXTRACTION_NOTES.md rather than
chasing it further.

## Spec table rules

- spec = name,x1,y1,x2,y2,cols,rows — PIXEL rect on the sheet, then the
  cell block the object should occupy in-game.
- Crop rect: include the whole object plus 1-2px margin. Do NOT include
  neighbors — the largest-component step keeps whatever blob is biggest in
  the rect, and a touching neighbor can win.
- cols x rows is about the object's FOOTPRINT + visual height in gameplay:
  - vending machine, phone booth: 1x2
  - shop front (konbini, ramen): 2x3
  - traffic light, street lamp: 1x2 (pole is thin; height carries it)
  - bench, planter: 1x1 or 2x1
  - car (if you must): 2x1
- When unsure, err on MORE rows for tall objects — bottom-anchoring keeps
  feet correct and the transparent top cells cost nothing.
- If you override a suggested/hinted rect, record the original AND the
  substitution reason in EXTRACTION_NOTES.md — undocumented substitutions
  are unrecoverable.

## Tolerance tuning

- `--tol` is Euclidean RGB distance from the bg color. Start 45.
- Holes in the object (windows/signs keyed out because they match bg
  brightness) → LOWER tol to 30.
- Halo of bg pixels around the object → RAISE tol to 55-60.
- Always pass `--bg R,G,B` sampled from the sheet's actual corner
  (auto-sampling fails on sheets whose corner is covered).

## Recipes by object type

### Buildings / shop fronts
Crop tight to the facade including the sign. Buildings key well because
they're big and solid. Watch for: rooftop AC units or signs that DETACH
from the building (separate component → lost). If the sign is its own
component, either crop so it touches the building or accept its loss.

### Thin tall objects (traffic lights, lamps, poles)
The pole survives, but signal HEADS with dark housings can key out against
a dark bg. Fix: lower tol to 30; if the head is truly bg-colored, this
object is unextractable — repaint or reprompt.

### Furniture / interiors (shelves, counters)
Rectangular, high contrast — the easiest extractions. Batch them: one
--spec per furniture piece, all in one command.

### Vehicles
Usually NOT worth it: wheels and shadows key badly, and a 32px top-down
car looks wrong next to procedural roads. Prefer removing cars from the
reference (flatfill) and not shipping car tiles.

## Failure modes -> fixes

| Symptom | Cause | Fix |
|---------|-------|-----|
| Output empty | rect is all bg, or tol consumed everything | check coords; lower tol |
| Only part of object extracted | object = multiple components, biggest won | tighten rect so parts touch, or accept |
| Neighbor object included | crop rect overlapped it | shrink rect |
| Gray halo around object | bg gradient; edge pixels differ from corner bg | raise tol; or repaint edges |
| Holes in sign/windows | those pixels match bg within tol | lower tol; or fill holes in an editor |
| Object tiny in its cell block | rect included lots of bg | crop tighter — scale is computed from the masked bbox |
| Object tiny even when cropped tight | small source | `--allow-upscale 2` (integer NEAREST keeps pixel-art crisp); reprompt only if 2x still lacks detail |
| Soft/semi-transparent fringe on edges | LANCZOS-style resampling | not possible here — resizing is NEAREST with binary alpha; if seen, the source itself had soft edges (reprompt "hard pixel edges, no anti-aliasing") |

## When to give up on an object

- Object color within ~20 RGB of bg everywhere (dark sign on dark bg)
- Object split into 3+ disconnected components you need (mobile, string
  lights)
- Semi-transparent elements (glass, smoke) — the alpha model is binary
Reprompt the sheet with better separation instead: "object on a flat dark
background, strong contrast, single connected silhouette".
