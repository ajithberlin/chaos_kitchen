# Framework Implementation Spec

Normative contract for implementing `docs/data-driven-content-design.md`.
All content values (maps, timings, sprites, scores) must be **extracted from the current source code** — do not invent values. Source files of truth:

- Levels/maps/tuning: `lib/game/level/level_def.dart` (`Levels.world1`, `_mapA`..`_mapD`, `_mapCafe`)
- Tile types + walkable + flammable: `lib/game/level/grid.dart`
- Char map + station creation: `lib/game/level/level_loader.dart`
- Items + sprites: `lib/game/components/item.dart`, `lib/game/recipes.dart` (`itemSpriteName`, `isPlatable`)
- Recipes: `lib/game/recipes.dart` (`Recipes.all`)
- Station behaviors + timings: `lib/game/chaos_kitchen_game.dart` (`_onInteract` ~:755, `_updateHoldInteraction` ~:939, `_updateStoves` ~:1024, `_tryCombine` ~:911, `_serve` ~:820)
- Tile sprites/fallback colors: `KitchenRenderer._tileSprites` / `_tileFallback` (~:1144-1228)
- Assets: `lib/game/assets_manifest.dart` (`load()` ~:363-449, JSON sidecars in `assets/images/**`)

---

## 1. On-disk content layout

```
assets/content/
  content_index.json
  tiles/kitchen.tiles.json
  tiles/cafe.tiles.json
  items/items.json
  recipes/recipes.json
  levels/<id>_<slug>.json        # one per level, replacing Levels.world1
```

`pubspec.yaml`: add `assets/content/` (and keep existing asset dirs; do NOT bundle `assets/maps/` — those stay design-time artifacts).

## 2. JSON schemas

### content_index.json
```json
{
  "version": 1,
  "sheets": [
    { "name": "kitchen_tiles", "role": "tiles", "theme": "kitchen",
      "image": "assets/images/tiles/kitchen_dishes_tiles.png",
      "index": "assets/images/tiles/kitchen_dishes_tiles.json" }
  ],
  "characters": [ { "id": "cat", "image": "...", "index": "..." } ],
  "effects":    [ { "id": "knife_cutting", "image": "...", "index": "..." } ],
  "tileFiles":   ["assets/content/tiles/kitchen.tiles.json", "assets/content/tiles/cafe.tiles.json"],
  "itemFiles":   ["assets/content/items/items.json"],
  "recipeFiles": ["assets/content/recipes/recipes.json"],
  "levelFiles":  ["assets/content/levels/1-1_first_shift.json", "..."]
}
```
- `role`: `tiles` | `items` | `ui`. `theme` on tile sheets replaces `tilesFor('kitchen'|'cafe')`.
- Sprite→sheet resolution: build one global map `spriteName -> (sheet, cell)` from all sheet sidecars at load (replaces the `drink_` prefix hack).
- Characters/effects keep their existing JSON sidecar formats (`cell`, `rows`, `frames_per_row`).

### tiles/*.tiles.json
```json
{
  "tiles": [
    { "id": "floor_a", "sprite": "floor_a", "walkable": true,  "flammable": false, "fallbackColor": "#3A3A44" },
    { "id": "crate_tomato", "sprite": "crate_tomato", "walkable": false, "flammable": false,
      "station": { "type": "dispenser", "item": "tomato_raw" } },
    { "id": "cutting_board", "sprite": "cutting_board", "walkable": false, "flammable": true, "canHoldItem": true,
      "station": { "type": "processor", "holdSeconds": 1.2, "effect": "knife_cutting",
                   "produces": { "tomato_raw": "tomato_chopped" } } },
    { "id": "sink", "sprite": "sink", "walkable": false, "flammable": false, "canHoldItem": true,
      "station": { "type": "processor", "holdSeconds": 1.0, "effect": "wash_bubbles",
                   "produces": { "plate_dirty": "plate" } } },
    { "id": "stove", "sprite": "stove", "walkable": false, "flammable": true, "canHoldItem": true,
      "station": { "type": "cooker" } },
    { "id": "belt_e", "sprite": "belt_e_0", "walkable": true, "flammable": false,
      "animation": { "frames": ["belt_e_0", "belt_e_1"], "fps": 8 },
      "station": { "type": "conveyor", "dir": "E", "speed": 40 } }
  ]
}
```
- Required fields: `id`, `sprite`, `walkable`. Defaults: `flammable:false`, `canHoldItem:false`, no `station`, no `animation`.
- `fallbackColor` is the renderer fallback when the sprite is missing (port `_tileFallback` colors).
- Station behavior `type` enum: `dispenser | processor | cooker | storage | serving | trash | conveyor`.
  - `processor.produces` maps input id → output id. Special ids: `"plate_dirty"` (a dirty plate) input, `"plate"` output (clean plate).
  - `cooker` reads per-item stages from the item def (see below). `accepts` comes from which items have cook stages.
  - `storage`: `{ "type": "storage", "accepts": [...], "capacity": 1 }` — covers dishRack/platingCounter/sauceTray semantics as they exist today.
  - `dispenser` with `"item": "plate"` covers plateStack.
- Tile ids are the enum names snake_cased: `TileType.crateTomato` → `"crate_tomato"`. Keep a single canonical mapping function so the old ASCII legend (char → id) in level files stays close to `LevelLoader._chars`.

### items/items.json
```json
{
  "items": [
    { "id": "tomato_raw", "sprite": "item_tomato", "platable": false },
    { "id": "patty_raw", "sprite": "item_patty_raw", "platable": false,
      "cook": { "stages": [
        { "at": 8.0,  "becomes": "patty_cooked" },
        { "at": 14.0, "becomes": "patty_cooked", "warn": true },
        { "at": 18.0, "becomes": "patty_burnt" } ] } },
    { "id": "coffee", "sprite": "drink_coffee", "platable": true }
  ]
}
```
- `platable` ports `isPlatable`. `sprite` ports `itemSpriteName`/`Item.spriteName`.
- Extract exact cook timings from `_updateStoves` (8/14/18 s).

### recipes/recipes.json
```json
{ "recipes": [
  { "id": "salad", "label": "Salad", "requires": ["tomato_chopped"],
    "baseScore": 60, "timeLimit": 45, "weight": 3, "plateSprite": "plate_salad" }
] }
```
- `requires` = unordered multiset (may contain duplicates). `plateSprite` replaces the hardcoded plate decision tree for full plates; single-item plates keep "reuse the dish sprite" behavior; empty/dirty plates keep `plate_empty`/`plate_dirty`.

### levels/*.json
```json
{
  "id": "1-1", "name": "First Shift", "tileset": "kitchen",
  "legend": { "#": "wall", ".": "floor_a", "T": "crate_tomato", "1": "spawn", "2": "spawn" },
  "map": ["################", "#..............#"],
  "duration": 150,
  "starThresholds": [150, 300, 450],
  "orderPool": ["salad", "burger"],
  "orderInterval": { "start": 14.0, "end": 8.0 },
  "hazards": { "fire": { "enabled": false, "startTime": 45.0 } },
  "boss": { "isBoss": false, "rushTime": 60.0 },
  "movers": [],
  "decor": []
}
```
- `map` rows are the exact ASCII rows from `level_def.dart`; `legend` maps every used char to a tile id; `"spawn"` marks player spawns (floor underneath = `floor_a`).
- `movers` entries:
```json
{ "id": "cart_1", "kind": "mover", "sprite": "counter_cart", "size": [1, 1],
  "path": [[4, 3], [9, 3]], "speed": 1.5, "loop": "pingpong",
  "collision": "solid", "station": { "ref": "counter" } }
```
  `kind`: `mover | door`. For `door`: `{ "kind": "door", "tiles": [[5,4],[5,5]],
  "rule": { "type": "timer", "period": 12.0, "openFor": 6.0 } }`. `collision`: `solid | carry`.
- `decor` entries: `{ "effect": "steam", "at": [3, 4], "loop": true, "priority": 5, "mirror": false }`.

---

## 3. Code architecture

### New: `lib/game/registry/`
- `tile_def.dart` — `TileDef` (id, sprite, walkable, flammable, canHoldItem, fallbackColor, animation, stationBehavior) + `StationBehavior` sealed class: `DispenserBehavior`, `ProcessorBehavior`, `CookerBehavior`, `StorageBehavior`, `ServingBehavior`, `TrashBehavior`, `ConveyorBehavior`; `TileAnimation {frames, fps}`. All `fromJson`.
- `item_def.dart` — `ItemDef` (id, sprite, platable, cookStages).
- `recipe_def.dart` — move `Recipe` here; add `fromJson`, `plateSprite` field; keep `multisetEquals`/`isSubsetOfRecipe` (move them along); delete old hardcoded `Recipes` class, replace with registry-backed lookup.
- `content_database.dart` — `class ContentDatabase { static Future<ContentDatabase> load(); }` holding `TileRegistry`, `ItemRegistry`, `RecipeRegistry`, `LevelRegistry` (simple `Map<String, T>` wrappers with `byId` that throws a descriptive `ContentException` on unknown id). Singleton accessible as `ContentDatabase.instance` after load. Validates cross-references at load (level orderPool → recipes; recipe requires → items; tile sprites → loaded sheets where possible) and reports all errors at once.
- `level_json.dart` — `LevelDef.fromJson` + `LevelsJson` loader for `List<LevelDef>`.

### Changed: existing files
- `lib/game/level/grid.dart` — delete `TileType` enum; `Grid.tiles` becomes `List<String>` (tile ids); `walkable(x,y)`/`flammable(x,y)` query `TileRegistry` (unknown id = wall-like: not walkable, not flammable, log warning once); add `setTile(x, y, id)` + `int revision` counter bumped on mutation (renderer caches per revision).
- `lib/game/level/level_def.dart` — `LevelDef` gains `fromJson`, `movers`, `decor`; delete `Levels.world1` + ASCII consts (they move to JSON). Consumers (`level_select.dart:34`, `results_screen.dart`, `host_lobby_screen.dart:283`, `join_lobby_screen.dart:99`) switch to `LevelRegistry` (`ContentDatabase.instance.levels.all` / `.byId`).
- `lib/game/level/level_loader.dart` — legend-driven; station creation = "tile def has a station behavior and needs a Station instance" (dispenser/processor/cooker/storage/serving need one; trash/conveyor/decor-only do not — port the exact current set from the loader switch); returns `LoadedLevel` with parsed `movers`/`decor` too.
- `lib/game/components/item.dart` — delete `ItemKind`; `Item` uses `String? itemId`; `spriteName` via `ItemRegistry` + plate logic (empty/dirty/single/full via recipe `plateSprite`, fallback `plate_full`); `Item.fromSpriteName` → `ItemRegistry.byId` with logged warning + graceful fallback on unknown.
- `lib/game/components/station.dart` — `type: TileType` → `tileDef: TileDef` (keep `gx,gy,item,progress,cooking`); `canHoldItem` from tile def.
- `lib/game/chaos_kitchen_game.dart` — replace behavior switches with dispatch on `station.tileDef.stationBehavior`; keep every current timing/constant identical; renderer `_tileSprites`/`_tileFallback` → tile def lookups; progress bars keyed off behavior type; `_syncStationEffects` generalized.
- `lib/game/assets_manifest.dart` — `AssetManifest.load(ContentDatabase)` reads sheets/characters/effects from `content_index.json`; global sprite resolver `spriteFor(String name)`; keep `IndexedSpriteSheet` + JSON sidecar contract; keep hardcoded order lists only as fallback when a sidecar is absent.
- `lib/net/protocol.dart` + host/client sessions — snapshot items carry **item ids** (not sprite names); bump `kNetProtocolVersion` to `'ck2'`; add content hash (sha1 of concatenated content files, first 8 hex chars) to the `start` message; mismatch → client shows an error instead of silently playing.
- `lib/ui/loading_screen.dart` — actually await `ContentDatabase.load()` + `AssetManifest` instead of the bare 700 ms timer (keep minimum splash duration).
- `lib/ui/hud.dart` — `_OrderCard`: lay out N icons instead of `.take(2)`.

### Phase B: movers / animated tiles / decor
- New `lib/game/components/mover.dart` — `Mover extends PositionComponent` (AABB size, path waypoints in tile coords, speed in tiles/sec, loop `loop|pingpong|once`, collision `solid|carry`, optional station ref) and `Door extends PositionComponent` (tiles list, timer rule; open = tiles walkable again via `Grid.setTile` restore, closed = blocked via dynamic obstacle list, NOT grid mutation — simpler: doors participate in the dynamic obstacle list only).
- Collision: extend `isBoxFree`/`isPixelFree` (`chaos_kitchen_game.dart` ~:728-749) to also test `List<Mover>`/`Door` AABBs. `carry` movers add their per-frame delta to a player whose hitbox bottom-center stands on the mover's top edge. Conveyor tiles add `dir * speed` to player velocity in `_updatePlayerMovement` when standing on them.
- Stations on movers: `Station.moverId`; world position follows mover; facing-tile interaction checks movers' tiles first.
- Animated tiles: `KitchenRenderer` advances `TileDef.animation` frames by accumulated time.
- Decor: at level load, spawn one `GameAnimationEffect` per `decor` entry.
- Network: `GameSnapshot` gains `movers: [{id, x, y, state}]`; client lerps them in `_applySnapshot`.
- Demo: add one new level `1-x_mover_demo.json` showcasing a moving counter cart + a timed door + an animated tile + one decor effect. Must appear in level select.

### Tools
- `tools/validate_content.dart` — `dart run tools/validate_content.dart` (pure Dart, reads files from disk, no Flutter): checks every level char has a legend entry resolving to a known tile id; orderPool ids resolve; recipe `requires` resolve to items; item sprites exist in a sheet sidecar; cook/processor chains reachable; spawns exist and are walkable; mover paths stay in-bounds and on walkable tiles. Exit code non-zero on failure. Also wire as a test in `test/content_validation_test.dart` (loads via the same code path the game uses).
- `tools/tmj_to_level.dart` — converts a Tiled JSON export (`assets/maps/*.json` shape: tilelayers Ground/Decor/Structures/Overhead + tileset image/columns) into our `.level.json`: gid → tile id via a `--legend` JSON (gid or tileset name → tile id), emits ASCII `map` + `legend`, preserves object-layer entries (if present) as spawns/movers/decor. Document usage.

### Tests
- Existing tests reference `TileType`/`ItemKind`/`Recipes` — update them to registry API, preserving their assertions' intent.
- New: registry round-trip tests (load content from `assets/content` in a test binding — check how `test/flutter_test_config.dart` handles assets today and follow it), mover collision test, snapshot round-trip with movers.
- `flutter analyze` clean, `flutter test` green.

---

## 4. Hard requirements

1. **Behavior preservation**: all current timings, scores, weights, maps, sprites, and interaction rules must be identical after the refactor (this is Phase 0+1 of the design doc merged).
2. **No hardcoded content left**: after Phase A, adding a recipe/item/level/tile = JSON only.
3. **Multiplayer still works**: host + client over the new snapshot; unknown content fails loudly via content hash.
4. Every JSON file in `assets/content/` must load; validator must pass in CI (`flutter test`).
