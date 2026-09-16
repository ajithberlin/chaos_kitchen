# Data-Driven Content Framework — Design Document

How to modify Chaos Kitchen so that **maps (with movable collision + animations), recipes, and items are pure data (JSON + sprites)**, and the game adapts automatically — no Dart changes needed to add content.

---

## 1. Why: current state

Today, almost everything is compiled into Dart. Adding one new item (the café drinks are the real-world example) requires touching **8–11 files in lockstep**:

| Concern | Where it lives now | Status |
|---|---|---|
| Level list + maps + tuning | `Levels.world1` const + ASCII strings, `lib/game/level/level_def.dart:74-235` | Hardcoded |
| Char→tile mapping, station creation | `LevelLoader._chars` + switch, `lib/game/level/level_loader.dart:29-122` | Hardcoded |
| Tile types, walkability, flammability | `TileType` enum (41 values), `lib/game/level/grid.dart:4-81` | Hardcoded enum |
| Collision | Flat static `Grid`; `walkable()` = `floorA`/`floorB` only | Static, nothing can move |
| Items | `ItemKind` enum (13) + `spriteName`/`fromSpriteName` switches, `lib/game/components/item.dart` | Hardcoded ×3 (also duplicated in `recipes.dart:32-75`) |
| Recipes | 10 `static const` in `lib/game/recipes.dart:78-183` | Hardcoded (but matched generically) |
| Station behavior (dispense/chop/cook/wash timings) | Switches in `ChaosKitchenGame` (`_onInteract` :755, `_updateHoldInteraction` :939, `_updateStoves` :1024) | Hardcoded magic numbers |
| Tile→sprite / fallback colors | `KitchenRenderer._tileSprites`/`_tileFallback`, `chaos_kitchen_game.dart:1144-1228` | Hardcoded |
| Asset inventory | Literal paths in `AssetManifest.load()`, `assets_manifest.dart:363-449` | Hardcoded (but sprite *positions* are JSON sidecars — the one good precedent) |
| Network snapshot | Fixed schema, `lib/net/protocol.dart:289-342`; level synced by id only | Fixed |

Good news — the seams already exist:

- `LevelDef` is already a pure data object; `orderPool` is already a list of recipe **id strings** resolved via `Recipes.byId`.
- Sprite sheets already have **JSON sidecars** (`{"tile_size":32,"tiles":{"name":[col,row]}}`) — data-driven sprite lookup with hardcoded fallback.
- Order matching/serving/scoring (`order_system.dart`, `scoring.dart`) and the HUD/network protocol are already **generic over recipe objects and sprite-name strings**.
- `assets/maps/*.json` (Tiled-format exports + `*_spec.json`) are an abandoned first attempt at data-driven maps — the format groundwork exists, it's just never loaded.
- `GameAnimationEffect` + `_syncStationEffects` is an existing pattern for world-anchored looping animations that can be generalized.

---

## 2. Target architecture

### 2.1 Content packages on disk

```
assets/content/
  content_index.json            # what to load: sheets, tile sets, item/recipe/level files
  tiles/kitchen.tiles.json      # tile + station definitions (properties + behavior)
  tiles/cafe.tiles.json
  items/items.json              # item definitions + transformations
  recipes/recipes.json          # recipe definitions
  levels/1-1_first_shift.level.json
  levels/2-1_cafe_service.level.json
  ...
```

Add `assets/content/` to `pubspec.yaml` (note: `assets/maps/` is currently **not** declared — the same step fixes that).

### 2.2 Runtime: one `ContentDatabase`, four registries

New directory `lib/game/registry/`:

| Class | Replaces | Keyed by |
|---|---|---|
| `ContentDatabase` | scattered hardcoded lists; loaded once at startup from `content_index.json` | — |
| `TileRegistry` → `TileDef` | `TileType` enum + all per-type switches | string id, e.g. `"cutting_board"` |
| `ItemRegistry` → `ItemDef` | `ItemKind` enum + 3 parallel switches | string id, e.g. `"tomato_raw"` |
| `RecipeRegistry` → `RecipeDef` | `Recipes` static consts | string id |
| `LevelRegistry` → `LevelDef` | `Levels.world1` const list | string id |

`TileDef` carries **properties as data**, eliminating every hardcoded enum check:

```json
{
  "id": "cutting_board",
  "sprite": "cutting_board",
  "walkable": false,
  "flammable": true,
  "canHoldItem": true,
  "station": { "type": "processor", "accepts": ["tomato_raw"], "holdSeconds": 1.2,
               "effect": "knife_cutting", "produces": { "tomato_raw": "tomato_chopped" } },
  "fallbackColor": "#8B5A2B"
}
```

This one object replaces today’s: `TileType` entry, `_chars` entry, loader station-switch case, `Grid.walkable`/`flammable` lists, `Station.canHoldItem`, `_updateHoldInteraction` branch, `_tileSprites`/`_tileFallback` entries.

---

## 3. Maps: data format, movable collision, animations

### 3.1 Level file format

Keep the ASCII-rows idea (compact, diff-friendly, matches existing `_spec.json`), but move it to JSON and replace the char→enum switch with a char→**tile-id** legend:

```json
{
  "id": "2-1",
  "name": "Café Service",
  "tileset": "cafe",
  "legend": { "#": "wall", ".": "floor_a", "C": "coffee_machine", "1": "spawn", "2": "spawn" },
  "layers": {
    "ground": ["....", "...."],
    "structures": ["#CC#", "...."]
  },
  "spawns": [[2, 2], [13, 7]],
  "orderPool": ["coffee", "latte"],
  "duration": 180,
  "starThresholds": [200, 400, 600],
  "orderInterval": { "start": 12, "end": 6 },
  "hazards": { "fire": { "enabled": true, "startTime": 45 } },
  "movers": [ ... ],
  "decor": [ ... ]
}
```

`LevelLoader.load()` is rewritten to read this JSON via `LevelRegistry`; `LoadedLevel` (grid + stations + spawns) stays as-is. Multiple layers map cleanly onto rendering priorities (ground −10, structures −10, overhead above players).

### 3.2 Movable collision — the `movers` section

New concept: **dynamic obstacles** that live outside the static grid. Types:

| Kind | JSON | Behavior |
|---|---|---|
| `mover` | path waypoints, speed, `loop: loop\|pingpong\|once` | Moves a solid AABB along the path; blocks (or carries) players |
| `door` | tile list + open/close rule (timer, item-delivered trigger) | Toggles walkability of its tiles |
| `conveyor` | direction, speed (can also be a per-tile `behavior` in the tile def) | Adds velocity to anything standing on it |
| `pushable` | — | Solid box the player can push (future) |

Example:

```json
"movers": [
  {
    "id": "cart_1",
    "kind": "mover",
    "sprite": "counter_cart",
    "size": [1, 1],
    "path": [[4, 3], [9, 3]],
    "speed": 1.5,
    "loop": "pingpong",
    "collision": "solid",
    "station": { "ref": "counter" }
  },
  {
    "id": "door_a",
    "kind": "door",
    "tiles": [[5, 4], [5, 5]],
    "rule": { "type": "timer", "period": 12.0, "openFor": 6.0 }
  }
]
```

Implementation:

1. **New component** `lib/game/components/mover.dart` — `Mover extends PositionComponent` with AABB, path follower, loop mode; a `MoverSystem` updates them host-side.
2. **Collision integration** — today movement is gated by `isBoxFree`/`isPixelFree` (`chaos_kitchen_game.dart:728-749`), which only asks the static grid. Extend it to also test the dynamic-obstacle list (a flat list is fine at this scale; add a spatial hash only if movers get numerous). `"collision": "carry"` additionally applies the mover's delta to any player standing on it.
3. **Grid mutation** — doors need `Grid.setTile(x, y, tileId)` + a dirty signal so `KitchenRenderer` redraws. (`Grid` is currently write-once.)
4. **Stations on movers** — `Station` gains an optional `moverId`; its world position follows the mover, so a moving counter keeps working (interact by facing tile → check movers first, then static grid).

### 3.3 Animations

Two flavors, both data-driven:

- **Animated tiles** — `TileDef.animation: { "frames": ["belt_0","belt_1","belt_2"], "fps": 8 }`. `KitchenRenderer` advances the frame by accumulated time instead of drawing a static sprite.
- **Anchored decoration effects** — level JSON `"decor": [ { "effect": "steam", "at": [3,4], "loop": true, "priority": 5, "mirror": false } ]`. At load, spawn one `GameAnimationEffect` per entry — this generalizes the existing `_syncStationEffects` pattern (`chaos_kitchen_game.dart:986-1018`) from "station-triggered" to "level-declared". Effect definitions (which sheet, frame count, fps) move into a JSON sidecar next to the effect sprite, extending the existing `manifest.effects` mechanism.

### 3.4 Networking movers (multiplayer)

The snapshot schema is fixed today; items already cross the wire as strings and the level as an id — good. For movers:

- Add a generic entity section to `GameSnapshot`: `"movers": [ { "id": "cart_1", "x": ..., "y": ..., "state": ... } ]` (host serializes in `_buildSnapshot`, client lerps positions in `_applySnapshot`). A generic `{type, id, props}` entity list is preferable to per-kind sections so future content syncs without protocol surgery.
- Add a **content hash** (e.g. first 8 chars of SHA-1 over all loaded content files) to the `start` message so host/client mismatched content fails loudly instead of silently.
- Bump `kNetProtocolVersion` when the snapshot schema changes.

---

## 4. Items: data format

`ItemDef` replaces the `ItemKind` enum and its three parallel switches (`Item.spriteName`, `Item.fromSpriteName`, `itemSpriteName` in recipes.dart) plus `isPlatable`:

```json
{
  "id": "patty_raw",
  "sprite": "item_patty_raw",
  "platable": false,
  "processes": [
    { "station": "stove", "mode": "cook", "stages": [
        { "at": 8.0,  "becomes": "patty_cooked" },
        { "at": 14.0, "becomes": "patty_cooked", "warn": true },
        { "at": 18.0, "becomes": "patty_burnt" } ] }
  ]
}
```

```json
{
  "id": "tomato_raw",
  "sprite": "item_tomato",
  "processes": [
    { "station": "cutting_board", "mode": "hold", "seconds": 1.2,
      "effect": "knife_cutting", "becomes": "tomato_chopped" }
  ]
}
```

Changes in code:

- `Item.kind: ItemKind?` → `Item.itemId: String`; plates keep `List<String> contents`.
- `spriteName` becomes a registry lookup (plate sprites keep their decision tree, keyed on recipe id instead of hardcoded salad/burger — see §5).
- `Item.fromSpriteName` → `ItemRegistry.byId`; **fix the silent "unknown → empty plate" fallback** (`item.dart:82-83`) to log a warning, since data-driven content makes unknown ids a real possibility.
- The hardcoded stove/chop/wash logic in `ChaosKitchenGame` (`_updateStoves` :1024, `_updateHoldInteraction` :939) becomes a generic interpreter: read `ItemDef.processes` entries matching the station type, run the timer, swap the item id. `Station.progress`/`cooking` already support this.

---

## 5. Recipes: data format

`RecipeDef` — fields already exist on `Recipe`; just load them:

```json
{
  "id": "deluxe_burger",
  "label": "Deluxe Burger",
  "requires": ["bun", "patty_cooked", "tomato_chopped"],
  "plateSprite": "plate_burger",
  "baseScore": 120,
  "timeLimit": 60,
  "weight": 2
}
```

- `required` stays an unordered multiset of item ids — `multisetEquals` / `isSubsetOfRecipe` (`recipes.dart:186-212`) and `OrderSystem.serve()` are already generic. No logic changes needed.
- `plateSprite` fixes the current hardcoded `plate_salad`/`plate_burger` decision tree (`item.dart:135-154`).
- `OrderSystem._pickRecipe` currently crashes on an unknown recipe id (`firstWhere` without `orElse`) — the registry loader must validate level `orderPool` ids up front instead.
- **HUD fix**: `_OrderCard` truncates to 2 icons (`hud.dart:431`). Change to lay out N icons (scaled) so recipes with 3+ ingredients render correctly.

---

## 6. Stations: parameterized behaviors

Replace per-type switch branches with a small set of behavior strategies, configured per tile def:

| Behavior `type` | Config | Covers today |
|---|---|---|
| `dispenser` | `item: "<itemId>"` | all crates/machines (`_onInteract` :760-772) |
| `processor` | `accepts`, `holdSeconds`, `effect`, `produces` | chopping, washing |
| `cooker` | per-item `stages` (see §4) | stove |
| `storage` | `accepts`, capacity | plate stack, dish rack, plating counter |
| `serving` | — | serving window/cloche (`_serve`) |
| `trash` | — | trash bin |

`ChaosKitchenGame._onInteract` shrinks from a type-switch to: `station.tileDef.stationBehavior.interact(game, player, station)`. New station types = new JSON, reusing these six behaviors; genuinely new behavior types are the only case that still needs Dart.

---

## 7. Asset loading

Extend the existing JSON-sidecar pattern to a full manifest:

```json
// content_index.json
{
  "sheets": [
    { "name": "kitchen_tiles", "image": "assets/images/tiles/kitchen_dishes_tiles.png",
      "index": "assets/images/tiles/kitchen_dishes_tiles.json", "role": "tiles" },
    { "name": "items", "image": "...", "index": "...", "role": "items" }
  ],
  "characters": [ ... ],
  "effects": [ { "id": "knife_cutting", "sheet": "...", "fps": 12 } ],
  "tiles": ["tiles/kitchen.tiles.json", "tiles/cafe.tiles.json"],
  "items": ["items/items.json"],
  "recipes": ["recipes/recipes.json"],
  "levels": ["levels/"]
}
```

- `AssetManifest.load()` iterates the index instead of literal paths; keep the declaration-order fallback only for backwards compat during migration.
- Sprite-name→sheet routing (`drink_` prefix hack, `assets_manifest.dart:92-93`) is replaced by the sheet index sidecars: build one global `spriteName → (sheet, cell)` map at load.
- `AudioManager` gets the same treatment later (list SFX in the index); not required for v1.

---

## 8. Migration plan (incremental, always green)

**Phase 0 — Registries, no format change.** Introduce `TileDef`/`ItemDef`/`RecipeDef` + registries, but populate them from the *existing* hardcoded Dart data (the enum values become id strings). Convert all consumers (`Grid.walkable`, renderer maps, interaction switches, `Item.spriteName`) to registry lookups. All existing tests must pass unchanged. *Deliverable: behavior identical, single source of truth.*

**Phase 1 — JSON loading.** Write the JSON files mirroring current content; `ContentDatabase` loads them at startup (replace the fake 700 ms timer in `LoadingScreen` with real preloading); delete the hardcoded tables. Declare `assets/content/` in pubspec. `Levels.world1` consumers (`level_select.dart:34`, `results_screen.dart:23-24`, `host_lobby_screen.dart:283`, `join_lobby_screen.dart:99`) switch to `LevelRegistry`. *Deliverable: adding a recipe/item/level = new JSON only.*

**Phase 2 — Movable collision + animations.** `Mover` component + dynamic-obstacle collision in `isBoxFree`; `Grid.setTile` + renderer dirty flag; animated tiles; `decor` placements; snapshot `movers` section + content hash. Ship one demo level featuring a moving cart counter, a timed door, and animated tiles. *Deliverable: the headline feature.*

**Phase 3 — Tooling.**
- `tools/validate_content.dart` (run as a CI test): every level char has a tile def; every order-pool id resolves; every recipe item id exists and has a sprite present in a loaded sheet; spawns are walkable; every dispenser item appears in at least one level's order pool path (modeled on the assertions already in `test/cafe_drinks_test.dart`).
- A level **preview renderer** (port of `assets/maps/create_cafe_map.py` to Dart, or keep Python) so designers see maps without launching the game.
- Optional **Tiled importer**: the existing `assets/maps/*.json` Tiled exports already carry Ground/Decor/Structures/Overhead layers — add object-layer support (spawns, movers) and a converter to `.level.json`, so designers can draw maps in the Tiled editor.

**Phase 4 — Polish.** Debug hot-reload of content files, content packs (folders loaded as mods), persistent unlock progress (currently in-memory static, `level_select.dart:8-20`).

---

## 9. Testing strategy

- Keep `test/cafe_drinks_test.dart` / `dishes_kitchen_test.dart` semantics but rewrite them against the registries — they become the template for "did my content wire up correctly".
- Add a golden **content validation test** that runs `tools/validate_content.dart` logic over the bundled content on every CI run.
- Add a **simulation test** per level: load level JSON headlessly, verify reachability (BFS over walkable + door tiles) that every recipe in the order pool can be completed (each required item's process chain exists on the map).
- Mover tests: collision blocking, door open/close timing, snapshot round-trip.

---

## 10. Summary of what changes vs. what survives

| Survives unchanged | Rewritten | New |
|---|---|---|
| Order matching/serving/scoring, `Grid` coordinate helpers, `LoadedLevel` shape, snapshot transport (TCP/UDP), HUD layout, camera, player movement code | `LevelDef`/`LevelLoader` (JSON), `Item`/`ItemKind` (ids), `Recipes` (registry), `TileType` (TileDef), interaction switches (behaviors), `AssetManifest.load` (index), `_OrderCard` icons | `ContentDatabase` + 4 registries, `Mover`/dynamic-obstacle layer, `Grid.setTile`, tile animations, decor placements, content validator, content hash in protocol |

The core game loop — move, interact, cook, serve, score — doesn't change at all. We're only moving **what** exists in the world from code into data, and teaching the collision/snapshot systems about **things that move**.
