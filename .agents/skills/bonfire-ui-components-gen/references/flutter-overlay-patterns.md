# Flutter overlay patterns

Use Flutter for screen-space HUD, controls, panels, minimaps, menus, dialogs,
focus/accessibility, scrolling, and text input. Keep state observable through
the target project's existing `Listenable`/notifier seam.

## Stateful pixel control

This example consumes generated `PixelUiAsset` metadata. It implements only
states supplied by the caller and falls back to `default`.

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PixelStateButton extends StatefulWidget {
  const PixelStateButton({
    super.key,
    required this.label,
    required this.states,
    required this.onPressed,
    this.width = 160,
    this.height = 48,
    this.busy = false,
  });

  final String label;
  final Map<String, PixelUiAsset> states;
  final VoidCallback? onPressed;
  final double width;
  final double height;
  final bool busy;

  @override
  State<PixelStateButton> createState() => _PixelStateButtonState();
}

class _PixelStateButtonState extends State<PixelStateButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.busy;

  PixelUiAsset get _asset {
    final state = !_enabled
        ? 'disabled'
        : _pressed
            ? 'pressed'
            : _hovered
                ? 'hover'
                : _focused
                    ? 'focused'
                    : 'default';
    return widget.states[state] ?? widget.states['default']!;
  }

  void _activate() {
    if (_enabled) widget.onPressed!.call();
  }

  @override
  Widget build(BuildContext context) {
    final asset = _asset;
    assert(!asset.nineSlice ||
        (widget.width > asset.padding * 2 &&
         widget.height > asset.padding * 2));
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor: _enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.forbidden,
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
          onTap: _enabled ? _activate : null,
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(asset.path),
                  centerSlice: asset.centerSlice,
                  fit: asset.scaling == PixelUiScaling.stretch
                      ? BoxFit.fill
                      : BoxFit.contain,
                  filterQuality: FilterQuality.none,
                ),
              ),
              child: Center(child: Text(widget.label)),
            ),
          ),
        ),
      ),
    );
  }
}
```

The `busy` input is a caller-controlled re-entry guard for purchases, spawns,
and transitions. Do not add a timer-based debounce when the underlying action
already exposes in-flight state.

## Nine-slice panels

Use `DecorationImage.centerSlice` in source-image coordinates. The generated
metadata already checks for a positive source center. At the widget boundary,
constrain the destination to exceed `2 * padding` on both axes. Use
`BoxFit.fill`; never scale the source image first and then reuse its old inset.

For tiled backgrounds, use `ImageRepeat.repeat` or an explicit clipped tile
layout rather than stretching. For `scaling: none`, preserve source aspect and
prefer integer multiples.

## Layered resource bars

Use the empty and filled art at identical full size. Clip the filled layer
from the left; do not resize it horizontally because that distorts pixels.

```dart
final progress = value.clamp(0.0, 1.0);
return Stack(children: [
  Image.asset(empty.path, filterQuality: FilterQuality.none),
  ClipRect(
    child: Align(
      alignment: Alignment.centerLeft,
      widthFactor: progress,
      child: Image.asset(filled.path, filterQuality: FilterQuality.none),
    ),
  ),
  if (progress == 1 && complete != null)
    Image.asset(complete.path, filterQuality: FilterQuality.none),
]);
```

Give the aligned filled image the same explicit width/height as the empty
image when parent constraints do not guarantee it.

## Overlay composition and state

- In a project already using a `Stack` around `BonfireWidget`, add HUD and
  conditional overlays there. Do not rewrite it merely to use named overlays.
- Where named Flame overlays already exist, add/remove them instead of keeping
  expensive hidden widget subtrees under `Visibility`.
- Observe `ChangeNotifier` with `AnimatedBuilder`/`ListenableBuilder`, or the
  project's existing state package. Components update the notifier; widgets
  render it. Never mutate the notifier from `build()`.
- Keep UI callbacks constructor-injected so tests can verify behavior without
  a live game.

## World-anchored Flutter UI

Use Bonfire 3.17.2 `FollowerWidget` for rich Flutter UI that follows a
`GameComponent`. It polls at roughly 30 fps and scales its child with camera
zoom. Render it only after the target is mounted, and remove any entry created
through `FollowerWidget.show()` during target/zone cleanup.

If the child must remain a fixed logical size, build a small overlay adapter
that reads `game.worldToScreen(target.absolutePosition)` and updates a
`ValueNotifier<Offset>` only when position/camera changes. Rebuild only the
`Positioned` child, not the entire HUD.

## Tests

Cover state precedence, tap cancel, keyboard activation, semantics, busy and
disabled behavior, minimum nine-slice destination, bar values at 0/partial/1,
minimap projection/clamping, and follower cleanup. Use pixel-art goldens for
nine-slice and layered-bar regressions when the project supports goldens.

