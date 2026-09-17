# Food worlds

Open Solo or Couch Co-op, then choose a destination in the world dropdown.
Each new world has one playable 24×16 shift, three recipes, two chef spawns,
a complete cooking/assembly/serving/washing loop, and animated tiles. New
destinations are available immediately; the original World 1 progression remains.
LAN hosts can also select these levels from their existing level picker.

See [the animated overview](worlds_overview.gif) for all six map layouts.

| World | Shift | Recipes |
| --- | --- | --- |
| 2 · Pancake Shop | Maple Morning | Strawberry Stack, Blueberry Stack, Maple Butter Stack |
| 3 · Singapore Shops | Kopitiam Corner | Hainanese Chicken Rice, Kaya Toast, Kopi Breakfast |
| 4 · Chinese Shops | Lantern Lane | Garden Dumplings, Chili Dumplings, Dumpling Noodles |
| 5 · Hotpot | Bubbling Courtyard | Mushroom Beef Pot, Tofu Beef Pot, Spicy Garden Pot |
| 6 · Crown Grill | Flame-Grilled Rush | Flame Classic, Crown Cheeseburger, Pickle Crown |
| 7 · Hawker Center | Satay Street | Satay Rice, Peanut Satay, Sambal Satay |

Crown Grill is an original restaurant identity inspired by the requested
flame-grilled burger-chain aesthetic. Food preparation is simplified for play:
one raw main ingredient cooks at each world's cooker; sides and sauces are
ready to plate. Kaya toast is dispensed ready-made.

## Assets and animation

- Original generated 4×4 prop/food sheets: `assets/world_sources/` (not bundled).
- Runtime 32px atlases and name indexes: `assets/images/tiles/*_world.{png,json}`.
- Recipes, items and tile behaviors: `assets/content/{recipes,items,tiles}/worlds.*.json`.
- Playable ASCII maps: `assets/content/levels/2-1_pancake.json` through `7-1_hawker.json`.
- Editable Tiled exports: `assets/maps/{theme}.json`, alongside `{theme}_tiles.png`
  and `{theme}_tiles.json`. Layout specs and GID maps are retained beside them.
- Static PNG and looping GIF previews: `assets/images/ui/generated/levels/*_preview.*`.

Cooker steam, hotpot bubbles, grill flames, signs, lamps and the hawker fan
have four frames at 4 fps. The game selects frames from simulation elapsed
time, so pausing freezes animation and network clients use the host clock.
Tiled exports use the same frame GIDs with 250 ms frame durations. Animated
GIFs are preview assets; the game draws the small atlas frames directly.

The Tiled exports use this repository's `Ground`, `Structures`, and `Decor`
layer names so `tools/tmj_to_level.dart` respects station precedence. The
unused Decor layer remains hidden; colliders have empty types and unique IDs.
Tileset paths are bare filenames next to the map. The importer fills default
gameplay settings, so retain the recipe pools and timings when reimporting.

## Rebuild

```sh
python3 tools/build_food_worlds.py
flutter test test/new_worlds_test.dart test/content_validation_test.dart test/all_levels_realtime_test.dart
python3 -m unittest test/new_world_assets_test.py
```

The builder needs Pillow, NumPy and SciPy, and uses the repository's
tile-object-extractor scripts. It also invokes pixel-file-compressor from
`~/.agents/skills/pixel-file-compressor/scripts/compress_image.py` when available;
override with `--compressor PATH`. No image API is needed to rebuild.

`build_report.json` records original and packed file sizes. Per-world asset
reports score all 39 cells against the skill's 32px, palette, silhouette and
alpha checks. The six runtime atlases together occupy roughly 49 KB, compared
with about 9.7 MB of generated source artwork. This is resolution and palette
reduction as well as PNG compression, not a lossless preservation of source art.

## Extraction notes

All six source sheets were inspected before extraction. The 16 row-major cells
are cooker, raw crate, side crate, vegetable crate, sauce, extra side, raw food,
cooked food, three finished dishes, table, chair, sign, lamp/fan and plant.
Bounds are computed as exact quarter divisions of the actual source dimensions;
no assumption is made that the generator returned the requested resolution.

Five sources have genuine alpha-zero backgrounds and use the direct alpha mask.
Singapore's opaque magenta background uses RGB `(255,0,255)` with tolerance 65.
Objects are cropped to their dominant connected silhouette, reduced using
nearest-neighbor sampling, given binary alpha and bottom-anchored with 2px padding.
No source is upscaled. Each cell is reduced to at most 64 palette entries before
packing; final atlas PNGs are optimized at compression level 9.

Side ingredients are taken from the upper food region of their crates. At 32px
some bowl/crate rims remain; these identify ingredient bins in the kitchen.
The Singapore kaya dispenser intentionally uses the finished-toast cell instead
of the jam jar because it serves prepared toast. The source hotpot dish pictures
show beef in broth; runtime recipes require the cooked beef item. Small detached
steam pixels may be removed by dominant-component extraction and are replaced
by native-pixel animated steam. Original reusable plate, sink, counter, serving
and trash art comes from the existing cafe atlas.

Floors are procedural, share identical outer borders within each theme, and use
two variants. They are not sliced out of a rendered scene. Source artwork and
temporary crops are never loaded by the game. The PNG preview compressor uses
`--no-crop`: map borders are intentional, not blank margins.
