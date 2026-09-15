# Chaos Kitchen — Pixel Art Assets Manifest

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

## items/items.png — 192x64 (6 cols x 2 rows), cell 32x32
JSON: `items/items.json`

`tomato_raw` [0,0], `tomato_chopped` [1,0], `patty_raw` [2,0], `patty_cooked` [3,0],
`patty_burnt` [4,0], `bun` [5,0], `plate_empty` [0,1], `plate_burger` [1,1],
`plate_salad` [2,1], `plate_full` [3,1], `key_icon` [4,1], `plate_dirty` [5,1]

## characters/chef1.png & chef2.png — 192x384 (4 cols x 8 rows), cell 48x48
JSON: `{"cell":[48,48],"rows":[...],"frames_per_row":4}`

Row order: `idle_down, idle_left, idle_right, idle_up, walk_down, walk_left, walk_right, walk_up`
- Columns = frames 0..3. Idle: 2-frame breathing (1px bob) duplicated to 4 frames.
- Walk: leg cycle apart/together/opposite-apart/together with 1px bob.
- Feet at cell bottom, horizontally centered; sprite ≈ 26px wide x 44px tall.
- chef1 accent (scarf/belt) = red `#dc322d`; chef2 = blue `#325ae6` (player 2).
- right rows are horizontal mirrors of left.

## characters/cat.png, dog.png, raccoon.png & chicken.png — 192x144 (4 cols x 3 rows), cell 48x48
JSON sidecars use the same contract as the chefs, with rows:
`idle_down, idle_left, idle_up`.
- Four idle frames per direction with subtle breathing and small accessory motion.
- Feet are bottom-aligned and every sheet is RGBA with transparent background.
- Right-facing playback mirrors the left row in code; no duplicate right row is stored.

## ui/icons.png — 160x32 (5 cols x 1 row), cell 32x32
JSON: `ui/icons.json`

`coin` [0,0], `star` [1,0], `timer` [2,0], `flame` [3,0], `heart` [4,0]

## Extras
- `validate_assets.py` — re-opens every PNG, checks RGBA mode, cell-multiple size,
  and scans for fully transparent (empty) cells; also regenerates checkerboard previews.
- `previews/*.png` — sheets composited on gray checkerboard at 2-3x for quick eyeballing.
