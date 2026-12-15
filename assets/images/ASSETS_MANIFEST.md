# kOZ Kitchen — Pixel Art Assets Manifest

All sheets are PNG RGBA (transparent background; floor tiles are opaque within their cell).
Style: 16-bit pixel, saturated warm palette, uniform 2px dark outline `#3a2a1a`, top-down.
No anti-aliasing (PIL NEAREST only).

## tiles/kitchen_tiles.png — 224x64 (7 cols x 2 rows), cell 32x32
JSON: `tiles/kitchen_tiles.json` → `{"tile_size":32,"tiles":{name:[col,row]}}`

| name | cell | notes |
|---|---|---|
| floor_a | [0,0] | light warm wood tile, subtle noise (opaque) |
| floor_b | [1,0] | darker wood variant (opaque) |
| wall | [2,0] | dark brick wall |
| counter | [3,0] | metal counter top + dark front edge |
| cutting_board | [4,0] | counter + wood board + knife marks |
| stove | [5,0] | black stove, blue flame motifs |
| sink | [6,0] | stainless sink + blue water |
| crate_tomato | [0,1] | wood crate + red tomatoes |
| crate_patty | [1,1] | wood crate + raw patties |
| crate_bun | [2,1] | wood crate + buns |
| plate_stack | [3,1] | counter + white plate stack |
| serving_window | [4,1] | counter + bell + window frame |
| trash_bin | [5,1] | green trash bin on floor |
| fire | [6,1] | hazard fire: orange/red flames + smoke dots |

## tiles/kitchen_dishes_tiles.png — 224x96 (7 cols x 3 rows), cell 32x32
JSON: `tiles/kitchen_dishes_tiles.json`

This preserves every original kitchen tile and adds `dish_rack`,
`dish_crate_ramen`, `dish_crate_sushi`, `dish_crate_pizza`,
`plating_counter`, `serving_cloche`, and `sauce_tray` on row 2.

## source/cafe/cafe_reference_atlas.png — generated café reference source

The supplied café sheet is retained as the source reference. It is a
presentation sheet with labels/checkerboard removed at build time by
`build_cafe_reference_tiles.py`.

## tiles/cafe_dishes_tiles.png — 512x128 (16 cols x 4 rows), cell 32x32
JSON: `tiles/cafe_dishes_tiles.json`

The café theme uses a cream/mint terrazzo floor, green espresso brick, wood
counters, and the reference sheet's register, menu, pastry case, shelves,
seating, plants, doors, window, fridge, oven, ice bin, coffee bags, and drink
bar props. Legacy cooking sprites remain in the atlas so level `1-6` keeps its
existing workflows while gaining a complete café interior.

## items/items.png — 192x64 (6 cols x 2 rows), cell 32x32
JSON: `items/items.json`

`tomato_raw` [0,0], `tomato_chopped` [1,0], `patty_raw` [2,0], `patty_cooked` [3,0],
`patty_burnt` [4,0], `bun` [5,0], `plate_empty` [0,1], `plate_burger` [1,1],
`plate_salad` [2,1], `plate_full` [3,1], `key_icon` [4,1], `plate_dirty` [5,1]

## items/dishes_items.png — 192x96 (6 cols x 3 rows), cell 32x32
JSON: `items/dishes_items.json`

This preserves the original ingredient/plate cells and adds `dish_ramen`,
`dish_sushi`, `dish_pizza`, `dish_curry`, `dish_bento`, and
`dish_dumplings` on row 2.

## items/cafe_drinks.png — 128x32 (4 cols x 1 row), cell 32x32
JSON: `items/cafe_drinks.json`

Four transparent, game-ready drink sprites: espresso coffee, heart latte,
strawberry milkshake, and matcha latte. The first registered item atlas, `items/oz_pantry.png`, overrides these four drinks and supplies the ruby tomato, patties, bun and finished dishes across tickets, stations and held items.

## characters/oz_*.png

The source sheets retain their original filenames. The costume baker reads the bright toque position per frame and draws the witch hat, scout cap, tin funnel, crown or wizard hat above a contrasting tunic. It preserves the foot pivot, row timing and collision shapes.

Each 192×480 atlas uses 48×48 cells and a JSON sidecar listing ten rows.
The six straight-facing rows use `idle_down, idle_left, idle_up, walk_down,
walk_left, walk_up`. The four three-quarter rows use `idle_down_left,
idle_up_left, walk_down_left, walk_up_left`.
- Four idle frames per direction with subtle breathing and small accessory motion.
- Four walk frames per direction with distinct stride phases.
- Feet are bottom-aligned and every sheet is RGBA with transparent background.
- Right-facing playback mirrors the matching left-facing row.

## effects/knife_cutting.png, wash_bubbles.png, sprint_wind.png & dirt_sprint.png — 192x48 (4 cols x 1 row), cell 48x48
Each standalone effect has four looping frames and its own JSON sidecar. Effects
are not character-based: the knife overlays active cutting boards, bubbles
overlay active sinks, wind renders behind sprinting players, and dirt sits at
their feet while sprinting.

## ui/icons.png — 160x32 (5 cols x 1 row), cell 32x32
JSON: `ui/icons.json`

`coin` [0,0], `star` [1,0], `timer` [2,0], `flame` [3,0], `heart` [4,0]

## Emerald Road art direction

Use 64×32 isometric diamonds, a 48px chef cell and nearest sampling. Keep gold bricks low contrast beneath actors, with deep plum outlines, jade enamel and warm upper-left highlights. Keep the HUD inside the platform safe area. Camera effects follow the simulation clock.

The following original assets were generated with OpenAI ImageGen from text prompts and stored at source resolution.

- `hero/emerald_road.png` pairs an orange cat witch and a feather-capped dog with a cooking stall, yellow brick road and Emerald City at sunset. Keep the left third dark for the title.
- `hero/forest.png` frames a twilight clearing with poppies, mushrooms and an emerald skyline. Keep the centre clear for the kitchen.
- `../logo/koz.png` uses faceted emerald lettering, a gold outline, purple hat, ribbon and crossed kitchen utensils on transparency.

## ui/generated/chaos_kitchen_ui_stickers.png — 1254x1254 RGBA

AI-generated transparent pixel UI sheet for Flutter overlays. It contains
button plates, action buttons, order tickets, telemetry chips, a star badge,
a level pin, and a fire badge. `components_v3/manifest.json` records the
automatically extracted reusable regions.

## ui/generated/nine_slice/

`primary_button.png` and `secondary_button.png` are isolated button plates.
Their 9-piece validation outputs live in `primary_button_parts_v3/` and
`secondary_button_parts_v3/`; each has a zero-warning `manifest.json` with
Flutter/Unity/Godot/Flame inset hints. Flutter renders the source plates with
`Canvas.drawImageNine` so the corners and rivets never stretch into a second
button.

## Extras
- `validate_assets.py` — re-opens every PNG, checks RGBA mode, cell-multiple size,
  and scans for fully transparent (empty) cells; also regenerates checkerboard previews.
- `previews/*.png` — sheets composited on gray checkerboard at 2-3x for quick eyeballing.
