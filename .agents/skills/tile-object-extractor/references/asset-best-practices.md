# 2D Top-Down Asset Best Practices (32×32)

The rules this skill's scripts follow and `validate_assets.py` grades against.
Target aesthetic: modern "32-bit" high-color pixel art on a strict 32×32 grid —
retro nostalgia with modern quality-of-life. Balance clean retro silhouettes
against modern crispness and performance.

## Contents
- Grid & resolution
- Art direction & visual clarity
- Tileset construction (47-tile rule, variations, transitions)
- File management & exporting
- How the scripts enforce this
- The validator's rubric

## Grid & resolution

- **Base resolution:** strict **32×32** primary tiles — enough room for
  detail while staying easy to animate. `--cell 32` is the default everywhere.
- **Characters & props:** 16×32 or 32×32 bounding boxes depending on
  proportions. Larger bosses / set pieces scale in grid multiples (64×64,
  96×96) so everything stays locked to the base grid.
- **Author native, scale integer:** author strictly at native pixel size
  (32×32). Do NOT author at 4K. Blow art up in-engine with **integer scaling
  (2×/4×/8×)** so pixels stay sharp — never fractional scale (blur).
- **Pixel-perfect camera:** use a pixel-perfect camera (e.g. Unity's Pixel
  Perfect Camera package, or the engine equivalent) so art stays crisp and
  aligned to real screen pixels — no tearing or shimmer during camera moves.

## Art direction & visual clarity

- **Clean silhouettes:** characters and vital items have distinct,
  instantly recognizable shapes — readable from the shadow alone. The
  validator's `silhouette` rule flags objects that break into detached blobs.
- **Minimalist detailing:** don't over-detail a 32×32 tile — clutter becomes
  visual noise and muddies the screen. Strong, clean lines keep the visual
  hierarchy pointing at interactive elements and characters. The `palette`
  rule penalizes muddy, high-color-count tiles.
- **Restricted palette:** even in high-color "32-bit" style, restrict the
  palette on purpose. Use **cooler, desaturated** colors for ground and
  background tiles; reserve **vibrant, saturated** colors for the player,
  enemies, and interactive objects. `procedural_tiles.py` ships desaturated
  ground/street tiles for exactly this reason.
- **One perspective, everywhere:** pick **true top-down** (classic GTA) OR
  **3/4 top-down** (Zelda / Pokémon) and apply it universally to props, walls,
  and characters. Mixing the two warps the world.

## Tileset construction

- **Seamless interconnectivity:** a tile is never designed in isolation — it
  must tile with copies of itself. The top edge of a dirt tile must meet the
  bottom edge of the next dirt tile with no seam. Procedural tiles use
  spatially-independent noise and wrap-on-modulo patterns to stay seamless.
- **The 47-tile rule (autotiling):** natural environments usually need a full
  autotile set — a center tile, straight edges, and inner + outer corners
  (the standard "blob"/47-tile set). Budget for the full set when a material
  needs organic edges, not just a single center tile.
- **Variations:** to hide grid repetition on large fields (grass, stone),
  make **2–5 slight variations** of your most common center tiles.
  `procedural_tiles.py --variants N` emits these.
- **Transition tiles:** where two materials meet (grass→dirt, sand→water),
  design dedicated border tiles so the boundary isn't a hard grid line.
  `procedural_tiles.py` ships `grass_sand` / `sand_water` transitions with all
  four rotations.

## File management & exporting

- **Sprite atlases:** pack individual 32×32 tiles into larger sheets
  (256×256, 512×512) to cut texture draw calls. `pack_tileset.py` does this.
- **Power of two:** final sheets must be power-of-two on both axes
  (128 / 256 / 512 / 1024) for optimal GPU memory compression.
  `pack_tileset.py --pow2` (default) pads to the next power of two; the
  validator's `pow2` rule fails atlases that aren't.
- **PNG only:** export final assets as **PNG** — lossless, sharp edges,
  perfect transparency. The validator's `format` rule fails non-PNG.

## How the scripts enforce this

| Rule | Script that produces it | Script that checks it |
|------|-------------------------|-----------------------|
| 32×32 grid | all (`--cell 32` default) | `validate_assets.py` grid |
| Integer scaling | (engine-side; documented) | — |
| Binary alpha / crisp edges | `extract_objects.py` (NEAREST) | `validate_assets.py` alpha |
| Restricted palette | `procedural_tiles.py` (desaturated) | `validate_assets.py` palette |
| Clean silhouette | `extract_objects.py` (largest component) | `validate_assets.py` silhouette |
| Variations | `procedural_tiles.py --variants` | — |
| Transitions | `procedural_tiles.py` | — |
| Power-of-two PNG atlas | `pack_tileset.py --pow2` | `validate_assets.py` pow2 |

## The validator's rubric

`validate_assets.py` scores each PNG 0–100 over the applicable weighted rules
and ranks worst→best. Kinds are auto-detected (override with `--kind`):

- **base** — opaque single-cell ground/street tile. Graded on grid, format,
  palette (alpha auto-passes since it's fully opaque).
- **object** — has transparency (extracted prop). Adds alpha (must be binary)
  and silhouette (one dominant connected component).
- **atlas** — packed tileset PNG. Adds pow2; palette/silhouette skipped
  (an atlas is many tiles). Auto-detected by name containing
  `tileset`/`atlas`/`sheet`, or force with `--atlas NAME`.

Weights: grid 25, alpha 20, palette 15, silhouette 15, pow2 15, format 10
(only the applicable rules for a given kind count toward its score). Use
`--min-score` as a CI gate — the script exits non-zero if any asset is below it.
