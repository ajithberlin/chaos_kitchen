# Flame and Bonfire component patterns

Use a game component only when UI belongs to world coordinates, must update
with `dt`, follows another component in the game tree, participates in game
input/collision, or should scale/move with the camera.

## Verify the installed API first

Read `pubspec.lock` and the installed sources before choosing mixins. Relevant
APIs differ across versions:

- Flame 1.37.0 provides `SpriteComponent`, `HudMarginComponent`,
  `TapCallbacks`, and hover callbacks.
- Bonfire 3.17.2 provides `GameDecoration`, `TapGesture`, `Sensor<Player>`,
  `BonfireGameInterface.worldToScreen`, and `FollowerWidget`.
- In LangCity, use Bonfire's actual 3.17.2 signatures; do not paste an example
  from a newer Flame/Bonfire release.

## World marker as a target child

When the marker should inherit a target's transform, add it as that target's
child. Position is then local and no polling/update loop is needed:

```dart
class WorldMarker extends GameDecoration with TapGesture {
  WorldMarker({
    required String asset,
    required Vector2 targetSize,
    required this.onPressed,
  }) : super.withSprite(
          sprite: Sprite.load(asset),
          position: Vector2(targetSize.x / 2, -8),
          size: Vector2.all(32),
          anchor: Anchor.bottomCenter,
          renderAboveComponents: true,
        );

  final VoidCallback onPressed;

  @override
  void onTap() => onPressed();
}

// After the target is mounted and when ownership makes cleanup explicit:
await target.add(WorldMarker(
  asset: CityBuilderUiAssets.markerQuestDefault.flameKey(),
  targetSize: target.size,
  onPressed: onQuestPressed,
));
```

Because the marker is a child, removing the target removes the marker. If the
target's size changes, update the marker's local position from the owning
component rather than searching the world each frame.

## Independent following component

Use an independent component only when it cannot be a target child. Keep both
components in the same coordinate space and update the existing vector to
avoid allocating each frame:

```dart
class FollowingMarker extends SpriteComponent {
  FollowingMarker({required this.target, required super.sprite})
      : super(size: Vector2.all(32), anchor: Anchor.bottomCenter);

  final PositionComponent target;
  final Vector2 offset = Vector2(0, -8);

  @override
  void update(double dt) {
    super.update(dt);
    if (target.isRemoved) {
      removeFromParent();
      return;
    }
    position.setFrom(target.position);
    position.add(offset);
  }
}
```

If target and marker do not share a parent coordinate system, convert once at
the ownership boundary or use a Flutter projection. Do not assign
`absolutePosition` to a component whose parent expects local coordinates.

## Input

- For a Bonfire `GameComponent`, use Bonfire's `TapGesture`; implement
  `onTapDown`, `onTapUp`, `onTapCancel`, and `onTap` as needed.
- For a pure Flame component, use `TapCallbacks`/hover callbacks only after
  confirming the root game installs Flame's event dispatchers.
- Keep hit areas intentional and debug them separately from transparent sprite
  bounds.
- Guard game-changing actions with state owned by the action/service, not an
  arbitrary timer.

Canvas UI cannot provide Flutter's focus, semantics, text input, or scrolling
quality. If those are requirements, use a projected Flutter overlay.

## HUD components versus Flutter HUD

`HudMarginComponent` is appropriate for lightweight canvas elements that must
stay at a viewport margin and update in the game loop. Prefer Flutter for
ordinary buttons, panels, resource text, inventory, and menus. Do not recreate
an existing Flutter HUD as Flame components solely for consistency with the
game engine.

## Asset loading and rendering

- Use manifest source sizes and explicit anchors.
- `Sprite.load` uses Flame's `assets/images/` prefix by default. Pass the
  generated asset's `flameKey()` rather than its full Flutter bundle `path`.
  Supply a custom prefix to `flameKey(imagesPrefix: ...)` when the project
  changes `Flame.images.prefix`.
- Keep fixed icons/markers at their intended aspect ratio.
- Load through the game's asset cache (`Sprite.load`/existing loader) rather
  than decoding the same image per instance.
- Use integer-friendly positions where possible to avoid shimmering.
- For resizable nine-slice UI, prefer Flutter's `DecorationImage.centerSlice`
  unless the installed Flame nine-tile API matches the asset's exact layout.

## State bridge and lifecycle

Game components may call methods on the project's existing notifier/service;
Flutter observes it. Do not call Flutter `setState` from a component or have a
widget poll arbitrary game fields from `build()`.

Own every listener, timer, overlay entry, and following component. Remove it in
`onRemove`/`dispose`, or make it a target child so component-tree removal owns
cleanup. Verify zone replacement while a marker is visible.

## LangCity specifics

- `BonfireWidget` owns the internal game; `LangcityGame.zoneComponents()` only
  assembles components in render order.
- Add world components through the existing zone/component assembly path.
- Keep screen overlays in `GamePage`'s surrounding `Stack` unless a task has a
  separate reason to change that architecture.
- Use `SimplePlayer`/`SimpleNpc` and the Bonfire input/sensor conventions noted
  in the repository `AGENTS.md`.

## Tests

Test source asset loading, source size/anchor, tap down/cancel/up transitions,
following at multiple positions, target removal, zone replacement, and camera
zoom behavior. A fixed-size projected Flutter marker and a world-space marker
should have intentionally different zoom expectations.
