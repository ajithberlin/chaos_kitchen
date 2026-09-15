# Chaos Kitchen

An Overcooked-style 2D kitchen time-management game built with **Flutter + Flame**.

Chop tomatoes, grill patties, assemble burgers, wash plates, put out fires and
survive the dinner rush — solo or with a friend on the same keyboard.

## Run

```bash
flutter pub get
flutter run -d chrome      # or: flutter run -d windows / macos / linux
```

> Keyboard input is required, so desktop/web targets are recommended.

## Controls

| Action            | Player 1      | Player 2        |
|-------------------|---------------|-----------------|
| Move              | W A S D       | Arrow keys      |
| Interact / hold   | Space         | Right Ctrl      |
| Throw (2 tiles)   | Left Shift    | Right Shift     |

Hold *interact* at a cutting board to chop (1.2 s), at the sink to wash a dirty
plate (1 s), or next to a fire to extinguish it (1 s).

## Gameplay (per GDD)

- **Grid** 16x10 logical tiles of 32 px, continuous movement with
  axis-sliding grid collision (4.1).
- **Interactions** (4.2): take from crates / plate stack, place, pick up,
  combine food onto plates, serve at the window, discard at the trash.
- **Ingredient states** (4.4): RAW -> CHOPPED (board), RAW -> COOKING ->
  COOKED (done window 8–14 s) -> BURNT (18 s) on the stove, with a progress
  ring; PLATED on plates.
- **Orders** (4.3): weighted random recipes (salad / burger / deluxe),
  spawn interval ramps up over the level, timeouts cost points; HUD order
  cards show remaining-time bars.
- **Serving grades** (4.5): PERFECT (exact match), PARTIAL (valid subset),
  WRONG (penalty). Served plates come back dirty.
- **Scoring** (4.6): base + time bonus, combo multiplier up to x2.0 with a
  6 s decay window.
- **Hazards** (4.7): fires ignite flammable tiles and spread BFS-style;
  boss level doubles the order rate after 2:30.
- **Throwing** (4.9): toss the held item 2 tiles; it lands on an empty
  counter or on the floor (walk over it to pick it up).
- **Levels**: World 1 with 1-1 .. 1-Boss, ASCII-map defined layouts,
  per-level order pools, durations and 1/2/3-star thresholds (5.3).
- **Flow**: Title (1P/2P) -> Level select -> Game -> Results (stars, score,
  retry / next level), via Flutter `Navigator` + `GameWidget` overlays.

## Tech notes (why the code looks the way it does)

- **Flame `^1.18.0` only — no bonfire.** The codebase deliberately restricts
  itself to the most stable Flame API surface: `FlameGame` +
  `KeyboardEvents`, `PositionComponent` / `SpriteAnimationComponent`,
  `Sprite`, `SpriteAnimation.fromFrameData`, and manual `Canvas` rendering
  (`drawRect` / `drawImageRect` / `drawArc`). No Camera v2 APIs, no
  experimental mixins. Game screens are wrapped by plain Flutter widgets
  (`GameWidget` + one `hud` overlay) because `Navigator`-based flow is the
  most reliable option.
- **Logic / rendering split**: grid, stations, items, orders, scoring and
  the fire simulation are pure Dart classes; rendering lives in
  `KitchenRenderer`, `FireRenderer`, `Player` and the Flutter HUD.
- **Asset contract & fallbacks**: all art goes through `AssetManifest`
  (`lib/game/assets_manifest.dart`). Each sheet has a JSON sidecar
  (`{"tile_size":32,"tiles":{name:[col,row]}}`); if the JSON is missing or
  malformed the loader falls back to hardcoded declaration-order indices.
  Character sheets use `{"cell":[48,48],"rows":[...],"frames_per_row":4}`.
  If an image itself fails to load, the renderer draws colored rectangles
  instead of crashing.

### Expected asset files

```
assets/images/tiles/kitchen_tiles.png|json      (32px cells; floor_a, floor_b,
      wall, counter, cutting_board, stove, sink, crate_tomato, crate_patty,
      crate_bun, plate_stack, serving_window, trash_bin, fire)
assets/images/items/items.png|json              (tomato_raw, tomato_chopped,
      patty_raw, patty_cooked, patty_burnt, bun, plate_empty, plate_burger,
      plate_salad, plate_full, plate_dirty, key_icon)
assets/images/characters/cat.png|json, dog.png|json, raccoon.png|json,
      chicken.png|json  (48x48, 3 idle rows x 4 frames)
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
    components/player.dart       # animal sprite + control schemes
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
