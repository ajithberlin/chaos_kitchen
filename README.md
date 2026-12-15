# kOZ Kitchen

An isometric pixel-art cooking game built with **Flutter + Flame**. Play 18 shifts across ten worlds.

Chop tomatoes, grill patties, assemble burgers, wash plates, put out fires and
survive the dinner rush — solo, with a friend on the same keyboard, or with up to six chefs over LAN.

![kOZ Kitchen title screen](docs/koz/title.png)

[Explore the Golden Brick Road](docs/koz/road.png) · [See Poppy Picnic in play](docs/koz/kitchen.png)

## Run

```bash
flutter pub get
flutter run -d chrome      # or: flutter run -d windows / macos / linux
```

Desktop supports keyboard play. Phones and tablets use an on-screen joystick and action buttons.

## Controls

| Action            | Player 1      | Player 2        |
|-------------------|---------------|-----------------|
| Move              | W A S D       | Arrow keys      |
| Interact / hold   | Space         | Right Ctrl      |
| Throw (2 tiles)   | Left Shift    | Right Shift     |

Keyboard movement follows the diamond edges. W goes up-right, D down-right, S down-left and A up-left. The joystick follows the direction you push it on screen. The colored marker at the chef’s feet points toward their interaction target.

Hold *interact* at a cutting board to chop (1.2 s), at the sink to wash a dirty
plate from the shared dirty queue (1 s on Normal), or next to a fire to extinguish it (1 s).

On touch devices the game runs full-screen with a camera that follows the
players. Player 1 is driven by an analog joystick (push it to the rim to
sprint) with compact translucent USE / THROW / DASH buttons on the right.

## Gameplay (per GDD)

- **Grid** 16x10 logical tiles of 32 px for standard kitchens; the café uses a
  24x16 room of 32 px tiles, with continuous movement and
  axis-sliding grid collision (4.1).
- **Interactions** (4.2): take from crates / plate stack, place, pick up,
  combine food onto plates, serve at the window, discard at the trash.
- **Ingredient states** (4.4): RAW -> CHOPPED (board), RAW -> COOKING ->
  COOKED (done window 8–14 s) -> BURNT (18 s) on the stove, with a progress
  bar; PLATED on plates.
- **Orders** (4.3): weighted random recipes (salad / burger / deluxe / ramen /
  sushi / pizza),
  spawn interval ramps up over the level, timeouts cost points; HUD order
  cards show remaining-time bars.
- **Difficulty and leveling**: choose Easy / Normal / Hard once in Settings. The saved choice applies across levels and hosted rooms; tapping a level starts immediately.
  Dish targets, recipe variety, customer patience, arrival pace, and hazards
  resolve from JSON balance profiles for 1–6 chefs. Stars require completed
  dishes; score is a separate record. Three-star ticket availability is tested,
  but targets and large-party map capacity remain provisional pending playtests.
- **Finite plates**: Normal starts with `chefs + 2` shared plates; Easy adds one,
  Hard removes one. Serving sends dirty plates directly to the washer queue.
  Hold interact empty-handed at a sink to wash later; clean plates return to
  the shared rack. Trashing food leaves a dirty plate instead of cleaning it.
- **Progression**: successful shifts unlock successors. Best results are saved
  by difficulty, mode, and party size with cosmetic rank rewards. Failed runs
  do not unlock shifts; LAN dropouts make the remainder practice-only.
- **Serving grades** (4.5): PERFECT (exact match), PARTIAL (valid subset, no points),
  WRONG (penalty). Served plates return dirty to the shared washer queue.
- **Scoring** (4.6): base + time bonus, combo multiplier up to x2.0 with a
  6 s decay window.
- **Hazards** (4.7): fires ignite flammable tiles and spread BFS-style;
  boss rush increases the order rate by difficulty after 2:30.
- **Throwing** (4.9): toss the held item 2 tiles; it lands on an empty
  counter or on the floor (walk over it to pick it up).
- **Levels** include seven Golden Brick Road shifts, six food destinations, the three-shift Moonlit Ferry route, Rainbow Tram and Emerald City. Silver Crossing introduces the Dawn Tray. Mermaid Relay adds a retractable aisle gate and the three-ingredient Tide Bento. Midnight Tide combines two timed gates with stove work, fires and a late rush. Earn a star to open the next ferry shift.
- **Transit kitchens** feature worktop conveyors and a moving prep trolley. Put food or a plate on a belt to send it to the next free belt or counter. Pick it up from either side. The trolley pauses at each endpoint for loading and unloading. Rainbow Tram stops at a platform for four seconds every 24 seconds, pausing its machinery. Emerald City runs two belts in opposite directions.
- **Customers** enter the pickup deck as their tickets appear, advance when the line moves and leave when their ticket is served or expires.
- **Flow**: Logo boot -> solo title -> Level select -> Game -> Results (stars, score,
  retry / next level), via Flutter `Navigator` + `GameWidget` overlays.

## Tech notes (why the code looks the way it does)

- **Flame — no bonfire.** The codebase sticks to a small Flame API surface:
  `FlameGame` + `KeyboardEvents`, `PositionComponent` /
  `SpriteAnimationComponent`, `Sprite`, `SpriteAnimation.fromFrameData`, and
  manual `Canvas` rendering (`drawRect` / `drawImageRect` / `drawArc`).
  The camera frames the projected kitchen below the order rail. Small solo screens track the chef. Shared-screen co-op fits the whole board. Game screens are wrapped by plain Flutter
  widgets (`GameWidget` + one `hud` overlay) because `Navigator`-based flow is
  the most reliable option.
- **Logic / rendering split**: grid, stations, items, orders, scoring and
  the fire simulation are pure Dart classes; rendering lives in
  `KitchenRenderer`, `Player` and the Flutter HUD.
- **Asset contract & fallbacks**: all art goes through `AssetManifest`
  (`lib/game/assets_manifest.dart`). Each sheet has a JSON sidecar
  (`{"tile_size":32,"tiles":{name:[col,row]}}`); if the JSON is missing or
  malformed the loader falls back to hardcoded declaration-order indices.
  Character sheets use `{"cell":[48,48],"rows":[...],"frames_per_row":4}`.
  If an image itself fails to load, the renderer draws colored rectangles
  instead of crashing.

### Rebuilding isometric art

Run `flutter test tools/bake_costumes.dart` to rebuild the five wardrobes and launcher artwork from the original animations. Run `python3 tools/build_isometric_art.py` from the repository root with Pillow installed. It builds the eleven theme atlases and the level cards from the registered kitchens. The cells are 64×64 RGBA with a 64×32 floor footprint centred at (32,48). The square logic grid still drives recipes, collision and multiplayer snapshots.

Run `flutter test test/all_levels_realtime_test.dart` to play the solo campaign on Easy, Normal and Hard through the keyboard controls. Run `python3 -m unittest test/isometric_assets_test.py` to check the tile coverage and animated frames.

### Expected asset files

```
assets/images/tiles/kitchen_tiles.png|json      (32px cells; floor_a, floor_b,
      wall, counter, cutting_board, stove, sink, crate_tomato, crate_patty,
      crate_bun, plate_stack, serving_window, trash_bin, fire)
assets/images/tiles/kitchen_dishes_tiles.png|json (32px cells; dish rack,
      ramen/sushi/pizza crates, plating counter, cloche, sauce tray)
assets/images/tiles/cafe_dishes_tiles.png|json       (512x128 packed 32px café
      atlas; bar equipment, service counters, pastry case, seating, plants,
      doors, window, fridge, oven, ice bin, dishes, and drinks)
assets/images/items/items.png|json              (tomato_raw, tomato_chopped,
      patty_raw, patty_cooked, patty_burnt, bun, plate_empty, plate_burger,
      plate_salad, plate_full, plate_dirty, key_icon)
assets/images/items/dishes_items.png|json       (ramen, sushi, pizza, curry,
      bento, dumplings)
assets/images/items/cafe_drinks.png|json        (coffee, latte, milkshake,
      matcha latte)
assets/maps/dishes_kitchen.json                  (16x10 Tiled map export)
assets/maps/cafe_service.json                    (24x16 Tiled map export)
assets/images/characters/oz_*.png (48x48, 10 rows x 4 frames, original JSON sidecars)
assets/images/items/oz_pantry.png|json (32px cells, enchanted ingredients and drinks)
assets/images/effects/knife_cutting.png|json, wash_bubbles.png|json,
      sprint_wind.png|json, dirt_sprint.png|json  (48x48, 4 frames each)
assets/images/ui/icons.png|json                 (coin, star, timer, flame, heart)
```

## Project structure

```
lib/
  main.dart
  game/
    chaos_kitchen_game.dart      # orchestration: input, movement, interaction
    assets_manifest.dart         # fault-tolerant sheet/animation loader
    recipes.dart                 # recipe book + multiset matching
    level/level_def.dart         # World 1 level definitions (ASCII maps)
    level/level_loader.dart      # ASCII -> Grid + stations
    level/grid.dart              # tile grid, walkability, flammability
    components/player.dart       # animal sprite + control/sprint schemes
    components/station.dart      # station state (item, progress)
    components/item.dart         # ingredient/plate model
    components/order.dart        # order + serve grades
    components/fire_hazard.dart  # fire ignition/spread/extinguish + renderer
    components/thrown_item.dart  # thrown item projectile
    systems/order_system.dart    # spawning, ramping, boss rush, timeouts
    systems/scoring.dart         # score, combo multiplier, decay
  ui/
    title_screen.dart
    level_select.dart
    game_screen.dart             # GameWidget host
    hud.dart                     # score/combo/timer/order cards overlay
    results_screen.dart
```
