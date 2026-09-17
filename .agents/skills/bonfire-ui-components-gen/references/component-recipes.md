# Component recipes

Complete, production-ready animated components that consume the generated
`PixelUiAsset` catalog. Copy the recipe the task needs, rename, and wire it to
the project's existing state seam. Every recipe disposes its own controllers
and never mutates state from `build()`.

Contents:
- [Animated drawer (any edge)](#animated-drawer-any-edge)
- [Glow loader](#glow-loader)
- [Data-driven XP / progress bar](#data-driven-xp--progress-bar)
- [Data binding](#data-binding)
- [Combining components](#combining-components)
- [Widget test checklist](#widget-test-checklist)

## Animated drawer (any edge)

Slides in from `left`, `right`, `top`, or `bottom` over a fade-in scrim.
Supports barrier-tap dismiss and drag-to-close. Shown through the nearest
`Overlay` (works above a `BonfireWidget` in the surrounding `Stack`).

```dart
import 'package:flutter/material.dart';

enum PixelDrawerEdge { left, right, top, bottom }

class PixelDrawerHandle {
  Future<void> Function()? _reverse;
  bool _closing = false;

  /// Animate out and remove the drawer. Safe to call more than once.
  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    await _reverse?.call();
  }
}

PixelDrawerHandle showPixelDrawer(
  BuildContext context, {
  required PixelDrawerEdge edge,
  required PixelUiAsset panel,
  required Widget child,
  double extent = 320,
  double lengthFraction = 1.0,
  bool barrierDismissible = true,
  Duration duration = const Duration(milliseconds: 280),
}) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  final handle = PixelDrawerHandle();
  entry = OverlayEntry(
    builder: (context) => _PixelDrawerHost(
      edge: edge,
      panel: panel,
      extent: extent,
      lengthFraction: lengthFraction,
      barrierDismissible: barrierDismissible,
      duration: duration,
      registerReverse: (reverse) => handle._reverse = reverse,
      onClosed: entry.remove,
      child: child,
    ),
  );
  overlay.insert(entry);
  return handle;
}

class _PixelDrawerHost extends StatefulWidget {
  const _PixelDrawerHost({
    required this.edge,
    required this.panel,
    required this.extent,
    required this.lengthFraction,
    required this.barrierDismissible,
    required this.duration,
    required this.registerReverse,
    required this.onClosed,
    required this.child,
  });

  final PixelDrawerEdge edge;
  final PixelUiAsset panel;
  final double extent;
  final double lengthFraction;
  final bool barrierDismissible;
  final Duration duration;
  final ValueSetter<Future<void> Function()> registerReverse;
  final VoidCallback onClosed;
  final Widget child;

  @override
  State<_PixelDrawerHost> createState() => _PixelDrawerHostState();
}

class _PixelDrawerHostState extends State<_PixelDrawerHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curve = _controller.drive(
    CurveTween(curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
  );
  bool _dismissing = false;

  bool get _isHorizontal =>
      widget.edge == PixelDrawerEdge.left ||
      widget.edge == PixelDrawerEdge.right;

  Alignment get _alignment {
    switch (widget.edge) {
      case PixelDrawerEdge.left:
        return Alignment.centerLeft;
      case PixelDrawerEdge.right:
        return Alignment.centerRight;
      case PixelDrawerEdge.top:
        return Alignment.topCenter;
      case PixelDrawerEdge.bottom:
        return Alignment.bottomCenter;
    }
  }

  Offset get _hiddenOffset {
    switch (widget.edge) {
      case PixelDrawerEdge.left:
        return const Offset(-1, 0);
      case PixelDrawerEdge.right:
        return const Offset(1, 0);
      case PixelDrawerEdge.top:
        return const Offset(0, -1);
      case PixelDrawerEdge.bottom:
        return const Offset(0, 1);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.registerReverse(_dismiss);
    _controller.forward();
  }

  Future<void> _dismiss() async {
    if (_dismissing) return;
    _dismissing = true;
    await _controller.reverse().orCancel;
    widget.onClosed();
  }

  void _onDrag(DragUpdateDetails details) {
    final delta = _isHorizontal ? details.delta.dx : details.delta.dy;
    final hiddenSign =
        (widget.edge == PixelDrawerEdge.left ||
                widget.edge == PixelDrawerEdge.top)
            ? -1.0
            : 1.0;
    _controller.value -= hiddenSign * delta / widget.extent;
  }

  void _onDragEnd(DragEndDetails details) {
    if (_controller.value > 0.5) {
      _controller.forward();
    } else {
      _dismiss();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.panel.nineSlice);
    final media = MediaQuery.sizeOf(context);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      child: Stack(children: [
        FadeTransition(
          opacity: _curve,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.barrierDismissible ? _dismiss : null,
            child: const ColoredBox(color: Color(0x99000000)),
          ),
        ),
        Align(
          alignment: _alignment,
          child: SlideTransition(
            position: Tween<Offset>(begin: _hiddenOffset, end: Offset.zero)
                .animate(_curve),
            child: GestureDetector(
              onPanUpdate: _onDrag,
              onPanEnd: _onDragEnd,
              child: SizedBox(
                width: _isHorizontal
                    ? widget.extent
                    : media.width * widget.lengthFraction,
                height: _isHorizontal
                    ? media.height * widget.lengthFraction
                    : widget.extent,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage(widget.panel.path),
                      centerSlice: widget.panel.centerSlice,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.none,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(widget.panel.padding),
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
```

Usage:

```dart
final drawer = showPixelDrawer(
  context,
  edge: PixelDrawerEdge.bottom, // or left / right / top
  panel: KitAssets.drawerPanelDefault,
  extent: 280,
  child: const InventoryPanel(),
);
// later: await drawer.close();
```

Keep the returned handle in the owning State/service and call `close()` from
`dispose()` if the owner can unmount first.

## Glow loader

Two-layer loader: a soft halo pulses below a spinning ring. Two sprites beat
one baked glow because opacity/scale animate per layer. Set `spin: false`
when the ring art is rotationally asymmetric.

```dart
import 'dart:math' as math;
import 'package:flutter/material.dart';

class PixelGlowLoader extends StatefulWidget {
  const PixelGlowLoader({
    super.key,
    required this.ring,
    required this.glow,
    this.size = 64,
    this.period = const Duration(milliseconds: 1600),
    this.spin = true,
    this.glowColor,
  });

  final PixelUiAsset ring;
  final PixelUiAsset glow;
  final double size;
  final Duration period;
  final bool spin;
  final Color? glowColor;

  @override
  State<PixelGlowLoader> createState() => _PixelGlowLoaderState();
}

class _PixelGlowLoaderState extends State<PixelGlowLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
            return SizedBox.square(
              dimension: widget.size,
              child: Stack(alignment: Alignment.center, children: [
                Opacity(
                  opacity: 0.35 + 0.65 * pulse,
                  child: Transform.scale(
                    scale: 1.0 + 0.18 * pulse,
                    child: Image.asset(
                      widget.glow.path,
                      width: widget.size,
                      height: widget.size,
                      filterQuality: FilterQuality.none,
                      color: widget.glowColor,
                      colorBlendMode: widget.glowColor == null
                          ? null
                          : BlendMode.modulate,
                    ),
                  ),
                ),
                Transform.rotate(
                  angle: widget.spin ? t * 2 * math.pi : 0,
                  child: Image.asset(
                    widget.ring.path,
                    width: widget.size,
                    height: widget.size,
                    filterQuality: FilterQuality.none,
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}
```

Usage: `const PixelGlowLoader(ring: KitAssets.glowLoaderRing, glow: KitAssets.glowLoaderGlow)`.
Remove the loader from the tree (or the overlay) when work completes; do not
keep it spinning under `Visibility`.

## Data-driven XP / progress bar

Fill follows the data, not the other way around: `fraction = currentXp /
maxXp` clamped to `[0, 1]` — 500 of 1000 XP renders exactly 50% filled. The
fill animates toward the new fraction whenever the inputs change, and the
filled art is clipped (never stretched) so pixels stay crisp. All three
states must share one canvas size; the asset pipeline guarantees this.

```dart
import 'package:flutter/material.dart';

class PixelXpBar extends StatelessWidget {
  const PixelXpBar({
    super.key,
    required this.currentXp,
    required this.maxXp,
    required this.empty,
    required this.filled,
    this.complete,
    this.width,
    this.height,
    this.fillDuration = const Duration(milliseconds: 600),
    this.showLabel = true,
    this.labelStyle,
    this.onLevelComplete,
  });

  final int currentXp;
  final int maxXp;
  final PixelUiAsset empty;
  final PixelUiAsset filled;
  final PixelUiAsset? complete;
  final double? width;
  final double? height;
  final Duration fillDuration;
  final bool showLabel;
  final TextStyle? labelStyle;
  final VoidCallback? onLevelComplete;

  double get fraction =>
      maxXp <= 0 ? 0.0 : (currentXp / maxXp).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final source = empty.sourceSize; // all states share this canvas
    final width = this.width ?? source.width;
    final height = this.height ?? source.height;
    return Semantics(
      label: 'Experience',
      value: '${(fraction * 100).round()} percent, $currentXp of $maxXp XP',
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: fraction),
        duration: fillDuration,
        curve: Curves.easeOut,
        onEnd: () {
          if (fraction >= 1.0) onLevelComplete?.call();
        },
        builder: (context, progress, _) {
          return SizedBox(
            width: width,
            height: height,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(empty.path,
                  fit: BoxFit.fill, filterQuality: FilterQuality.none),
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress,
                  child: Image.asset(
                    filled.path,
                    width: width,
                    height: height,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.none,
                  ),
                ),
              ),
              if (progress >= 1.0 && complete != null)
                Image.asset(complete!.path,
                    fit: BoxFit.fill, filterQuality: FilterQuality.none),
              if (showLabel)
                Center(
                  child: Text('$currentXp / $maxXp XP',
                      style: labelStyle, textAlign: TextAlign.center),
                ),
            ]),
          );
        },
      ),
    );
  }
}
```

Usage — 500 of 1000 XP fills exactly half the bar and animates there:

```dart
PixelXpBar(
  currentXp: profile.xp,
  maxXp: profile.xpToNextLevel, // e.g. 1000
  empty: KitAssets.xpBarEmpty,
  filled: KitAssets.xpBarFilled,
  complete: KitAssets.xpBarComplete,
  onLevelComplete: () => services.profile.applyLevelUp(),
)
```

## Data binding

Keep XP/loading state in the project's existing notifier/service; the widgets
above are pure projections of it. Example with the LangCity seam:

```dart
class ProfileService extends ChangeNotifier {
  int xp = 0;
  int xpToNextLevel = 1000;

  void addXp(int amount) {
    xp += amount;
    notifyListeners(); // PixelXpBar animates to the new fraction by itself
  }
}

ListenableBuilder(
  listenable: services.profile,
  builder: (context, _) => PixelXpBar(
    currentXp: services.profile.xp,
    maxXp: services.profile.xpToNextLevel,
    empty: KitAssets.xpBarEmpty,
    filled: KitAssets.xpBarFilled,
  ),
)
```

Never read game fields in `build()` or drive the fraction with a timer; one
`notifyListeners()` from the service is the whole update path.

## Combining components

Recipes compose without modification: a bottom drawer hosting the profile
panel, the XP bar bound to the service, and a glow loader shown while a
purchase is in flight. Loaders and drawers that outlive a button press must
be closed by the action's completion, not by a guessed timer.

## Widget test checklist

- Drawer: pump, settle, verify panel sits at the requested edge; tap the
  scrim and verify removal; drag past half and release, verify it closes;
  drag under half, verify it springs back; repeat for all four edges.
- Loader: verify it builds, the controller repeats (pump twice, expect
  repaint), and `dispose` stops the ticker (no pending timer exceptions).
- XP bar: `currentXp: 500, maxXp: 1000` → the `Align` `widthFactor` is 0.5;
  0 → 0.0; overflow (1200/1000) → 1.0; `maxXp: 0` → 0.0, no crash. Change
  the inputs mid-test and pump the duration to verify the fill animates and
  `onLevelComplete` fires only at 1.0.
- Semantics: drawer scopes a route; XP bar announces the percent.
