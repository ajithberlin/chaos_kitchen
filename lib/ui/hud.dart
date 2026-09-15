import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/assets_manifest.dart';
import 'pixel_ui.dart';

/// Immutable snapshot pushed by the game every frame.
class HudState {
  const HudState({
    required this.score,
    required this.combo,
    required this.multiplier,
    required this.timeLeft,
    required this.duration,
    required this.orders,
    required this.message,
    required this.levelName,
  });

  factory HudState.empty() => const HudState(
        score: 0,
        combo: 0,
        multiplier: 1,
        timeLeft: 0,
        duration: 1,
        orders: [],
        message: '',
        levelName: '',
      );

  final int score;
  final int combo;
  final double multiplier;
  final double timeLeft;
  final double duration;
  final List<OrderView> orders;
  final String message;
  final String levelName;
}

class OrderView {
  const OrderView({
    required this.label,
    required this.icons,
    required this.fraction,
  });

  final String label;
  final List<String> icons;
  final double fraction;
}

/// Flutter overlay HUD: a ticket rail for orders and compact service telemetry.
class KitchenHud extends StatefulWidget {
  const KitchenHud({super.key, required this.state});

  final ValueListenable<HudState> state;

  @override
  State<KitchenHud> createState() => _KitchenHudState();
}

class _KitchenHudState extends State<KitchenHud> {
  AssetManifest? _manifest;

  @override
  void initState() {
    super.initState();
    AssetManifest.load().then((m) {
      if (mounted) setState(() => _manifest = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HudState>(
      valueListenable: widget.state,
      builder: (context, s, _) {
        return IgnorePointer(
          child: Stack(
            children: [
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 720) {
                        return _compactHud(s);
                      }
                      return _wideHud(s);
                    },
                  ),
                ),
              ),
              if (s.message.isNotEmpty)
                Center(
                  child: PixelPanel(
                    color: KitchenPalette.ink.withValues(alpha: 0.9),
                    borderColor: KitchenPalette.butter,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 14),
                    child: Text(
                      s.message,
                      style: const TextStyle(
                        color: KitchenPalette.cream,
                        fontFamily: 'monospace',
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _wideHud(HudState s) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetricPanel(
          label: 'SCORE',
          value: '${s.score}',
          accent: KitchenPalette.butter,
          width: 142,
        ),
        const SizedBox(width: 10),
        if (s.combo > 0) ...[
          _MetricPanel(
            label: 'COMBO',
            value: 'x${s.multiplier.toStringAsFixed(1)}',
            accent: KitchenPalette.ember,
            width: 112,
            footer: '${s.combo} clean orders',
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 5),
                child: Text(
                  s.levelName.toUpperCase(),
                  style: const TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              _OrderRail(orders: s.orders, manifest: _manifest),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _TimerPanel(state: s),
      ],
    );
  }

  Widget _compactHud(HudState s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricPanel(
                label: 'SCORE',
                value: '${s.score}',
                accent: KitchenPalette.butter,
              ),
            ),
            const SizedBox(width: 8),
            _TimerPanel(state: s),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          s.levelName.toUpperCase(),
          style: const TextStyle(
            color: KitchenPalette.cream,
            fontFamily: 'monospace',
            fontSize: 9,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 70,
          child: _OrderRail(orders: s.orders, manifest: _manifest),
        ),
      ],
    );
  }

  static String _fmtTime(double t) {
    final secs = t.ceil();
    return '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
  }

  static Widget _sheetIcon(
      IndexedSpriteSheet? sheet, String name, double size) {
    if (sheet == null || sheet.image == null || !sheet.has(name)) {
      return SizedBox(width: size, height: size);
    }
    return CustomPaint(
      size: Size.square(size),
      painter: _SheetIconPainter(sheet, name),
    );
  }
}

class _MetricPanel extends StatelessWidget {
  const _MetricPanel({
    required this.label,
    required this.value,
    required this.accent,
    this.footer,
    this.width = 132,
  });

  final String label;
  final String value;
  final Color accent;
  final String? footer;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 62,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PixelFrame(fill: KitchenPalette.inkSoft, border: accent),
          PixelSticker(source: PixelStickers.chip, size: Size(width, 62)),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: accent,
                    fontFamily: 'monospace',
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (footer != null)
                  Text(
                    footer!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: KitchenPalette.smoke,
                      fontFamily: 'monospace',
                      fontSize: 6,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerPanel extends StatelessWidget {
  const _TimerPanel({required this.state});

  final HudState state;

  @override
  Widget build(BuildContext context) {
    final urgent = state.timeLeft < 20;
    final accent = urgent ? KitchenPalette.tomato : KitchenPalette.mint;
    return SizedBox(
      width: 128,
      height: 62,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PixelFrame(fill: KitchenPalette.inkSoft, border: accent),
          const PixelSticker(source: PixelStickers.chip, size: Size(128, 62)),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 5, 14, 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'TIME LEFT',
                  style: TextStyle(
                    color: accent,
                    fontFamily: 'monospace',
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _KitchenHudState._fmtTime(state.timeLeft),
                  style: TextStyle(
                    color:
                        urgent ? KitchenPalette.tomato : KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                PixelMeter(
                    value: state.duration <= 0
                        ? 0
                        : state.timeLeft / state.duration,
                    color: accent,
                    height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderRail extends StatelessWidget {
  const _OrderRail({required this.orders, required this.manifest});

  final List<OrderView> orders;
  final AssetManifest? manifest;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return PixelPanel(
        color: KitchenPalette.ink.withValues(alpha: 0.68),
        borderColor: const Color(0x445C5875),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: const Text(
          'No tickets yet — get your station ready.',
          style: TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final view in orders) ...[
            _OrderCard(view: view, manifest: manifest),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.view, required this.manifest});

  final OrderView view;
  final AssetManifest? manifest;

  @override
  Widget build(BuildContext context) {
    final urgent = view.fraction < 0.25;
    final accent = urgent ? KitchenPalette.tomato : KitchenPalette.butter;
    return Semantics(
      label: '${view.label} order',
      container: true,
      child: SizedBox(
        width: 154,
        height: 70,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PixelFrame(fill: KitchenPalette.cream, border: accent),
            const PixelSticker(
                source: PixelStickers.ticket, size: const Size(154, 70)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          view.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: KitchenPalette.ink,
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      for (final icon in view.icons.take(2))
                        Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: _KitchenHudState._sheetIcon(
                            manifest?.itemsForSprite(icon),
                            icon,
                            15,
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  PixelMeter(value: view.fraction, color: accent, height: 5),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws one named cell of an [IndexedSpriteSheet].
class _SheetIconPainter extends CustomPainter {
  _SheetIconPainter(this.sheet, this.name);

  final IndexedSpriteSheet sheet;
  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    final image = sheet.image;
    final srcPos = sheet.rects[name];
    if (image == null || srcPos == null) return;
    final src = Rect.fromLTWH(
      srcPos.x,
      srcPos.y,
      sheet.cellSize.toDouble(),
      sheet.cellSize.toDouble(),
    );
    final dst = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawImageRect(
        image, src, dst, Paint()..filterQuality = FilterQuality.none);
  }

  @override
  bool shouldRepaint(_SheetIconPainter oldDelegate) =>
      oldDelegate.name != name || oldDelegate.sheet != sheet;
}
