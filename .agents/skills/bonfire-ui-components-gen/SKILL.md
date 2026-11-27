---
name: bonfire-ui-components-gen
description: Create animated pixel-art and isometric UI components for Flutter Flame/Bonfire games — drawers sliding from any edge, glowing loaders, XP/progress bars that fill from live data, buttons, and panels. Use when the user asks for game UI components, HUD elements, menus, or overlays for Flame/Bonfire, especially when they want workable animated components (not just static art), when they describe a component without providing images (generate the art automatically), when they provide a UI asset folder or manifest.csv to turn into typed Dart code, or when they want component art generated and then built into functional widgets. Handles AI asset generation, sprite normalization, manifest building, typed catalog generation, and animation recipes.
---

# Bonfire UI Components Gen

## Overview

Turn a component request into working game UI: art (generated when the user
provides none) → manifest → typed Dart catalog → animated, data-driven
components. Screen-space layout belongs in Flutter; world-space or game-loop
behavior belongs in Flame/Bonfire. Never mix the two trees.

## Isometric kitchen controls

Chaos Kitchen draws scalable HUD and menu surfaces with `IsoPanelDecoration` in `lib/ui/pixel_ui.dart`. Use the same 2:1 top bevel, dark right face, pixel-aligned pins and upright text for connected UI. Change bevel depth on press. Bake illustrated assets such as the cloche ticket in `tools/build_service_art.py` and regenerate them with `python3 tools/build_isometric_art.py`. Inspect a full order rail at narrow and wide widths to verify the food, text and patience meter clear the bevel.

## Workflow

1. List the requested components and their behavior (drawer edges, loader
   style, what data drives each bar). Inspect the project's Flutter/Flame/
   Bonfire versions, overlay structure, and state services.
2. Resolve assets — exactly one of:
   - **User gave images/a manifest**: locate the asset root, validate, skip
     to step 4. Read [manifest-contract.md](references/manifest-contract.md)
     if validation fails.
   - **User gave nothing usable** (the common case): read
     [asset-generation.md](references/asset-generation.md) and generate one
     transparent sprite per state with the image_generation plugin. Do NOT
     ask the user for images first — generate, then show results.
3. Normalize every generated sprite with `trim_sprite.py` onto one shared
   canvas per family (layered states must be identical sizes):

   ```bash
   python3 <skill>/scripts/trim_sprite.py <raw.png> <kit/bars/xp_bar__empty.png> \
     --canvas 96x16 --alpha-threshold 12
   ```

   Name files `<component>__<state>.png` in category subdirectories.
4. Build and validate the manifest:

   ```bash
   python3 <skill>/scripts/images_to_manifest.py <asset-root> \
     --nine-slice <component>=<padding> \
     --asset-prefix <flutter-bundle-directory>
   ```

5. Generate the typed catalog and advisory plan:

   ```bash
   python3 <skill>/scripts/manifest_to_dart.py <manifest.csv> \
     --asset-root <asset-directory> \
     --asset-prefix <flutter-bundle-directory> \
     --dart-out <explicit-output.g.dart> \
     --plan-out <explicit-plan.md> \
     --library-name <lower_snake_case> \
     --class-name <UpperCamelCase>
   ```

6. Implement components from [component-recipes.md](references/component-recipes.md):
   animated drawer (any edge), glow loader, and data-driven XP bar are
   complete copy-and-wire recipes. Declare nine-slice panels in pubspec asset
   directories; the generator never edits `pubspec.yaml`.
7. For anything beyond the recipes, read only the relevant pattern reference:
   - Flutter HUD, panels, controls, bars: [flutter-overlay-patterns.md](references/flutter-overlay-patterns.md)
   - World components, `update(dt)`, Bonfire input: [flame-bonfire-patterns.md](references/flame-bonfire-patterns.md)
8. Format and test. Run the skill's unit tests plus the project's
   `flutter analyze` and widget tests. State which checks were unavailable.

## Placement decision

| Behavior | Use | Examples |
|---|---|---|
| HUD, menus, drawers, loaders, bars, scrolling | Flutter | drawer, glow loader, XP bar, buttons |
| Rich UI anchored to a world object | Flutter projection / `FollowerWidget` | markers, labels |
| World coordinates, `dt`, collision, game input | Flame/Bonfire | world markers, damage numbers |
| Asset does not reveal placement | Infer/ask from behavior | `shared` families |

## Implementation contract

- Centralize paths and metadata in the generated catalog; render pixel assets
  with `FilterQuality.none`.
- Generated art is only states and panels. Motion lives in Dart:
  `AnimationController` + `SingleTickerProviderStateMixin`, always disposed.
- Data-driven components take plain values (`currentXp`, `maxXp`) and project
  them (`fraction = current / max`, clamped); animate to new values with
  `TweenAnimationBuilder`, never with timers or per-frame polling.
- Use only manifest states; control precedence is
  `disabled → pressed → hover → focused → default`.
- Support tap cancel, barrier dismiss, semantics, and re-entry guards where
  relevant; close every overlay/loader on action completion.
- Never mutate state from `build()`; observe the project's existing
  `ChangeNotifier` with `ListenableBuilder`.
- Keep generated outputs (`*.g.dart`, manifest) separate from handwritten code.

## LangCity constraints

- Preserve `Services` and `ChangeNotifier`; do not add Riverpod/Provider/Bloc.
- Keep ordinary overlays in the `Stack` around `BonfireWidget` unless the task
  independently requires named game overlays.
- `LangcityGame` is a component-assembly helper, not a `BonfireGame` subclass.
- Check Bonfire 3.17.2 mixin signatures. Put tunables in `GameConfig`.

## Verification

```bash
python3 -m unittest discover -s <skill>/tests -v
python3 <skill>/scripts/trim_sprite.py --help
python3 <skill>/scripts/images_to_manifest.py --help
python3 <skill>/scripts/manifest_to_dart.py --help
```

Then run the real manifest through the generator, `dart format` its output,
and `flutter analyze` plus focused widget tests in the target project (edge
math for drawers, fraction mapping for bars, controller disposal for loaders).
