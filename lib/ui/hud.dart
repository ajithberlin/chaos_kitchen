import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/assets_manifest.dart';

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

  /// Sprite names from items.png (plate + ingredients).
  final List<String> icons;

  /// Remaining time fraction 0..1.
  final double fraction;
}

/// Flutter overlay HUD: score, combo, timer, order queue, messages.
/// Order icons are composed from items.png via a CustomPainter.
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
    // Sheets are cached by Flame.images after the game loads them, so this
    // resolves quickly and shares the same JSON/fallback logic.
    AssetManifest.load().then((m) {
      if (mounted) setState(() => _manifest = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HudState>(
      valueListenable: widget.state,
      builder: (context, s, _) {
        return Stack(
          children: [
            // Top bar.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 64,
              child: Container(
                color: const Color(0xAA263238),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Text(s.levelName,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
                    const SizedBox(width: 16),
                    _sheetIcon(_manifest?.icons, 'coin', 20),
                    const SizedBox(width: 4),
                    Text('${s.score}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(width: 16),
                    if (s.combo > 0) ...[
                      _sheetIcon(_manifest?.icons, 'flame', 20),
                      Text('x${s.multiplier.toStringAsFixed(1)}',
                          style: const TextStyle(
                              color: Colors.orangeAccent,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(width: 16),
                    ],
                    _sheetIcon(_manifest?.icons, 'timer', 20),
                    const SizedBox(width: 4),
                    Text(_fmtTime(s.timeLeft),
                        style: TextStyle(
                            color: s.timeLeft < 20
                                ? Colors.redAccent
                                : Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(width: 16),
                    // Order queue.
                    Expanded(
                      child: Row(
                        children: s.orders
                            .map(
                                (o) => _OrderCard(view: o, manifest: _manifest))
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Centre message (PERFECT! / Fire! ...).
            if (s.message.isNotEmpty)
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    s.message,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
          ],
        );
      },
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

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.view, required this.manifest});

  final OrderView view;
  final AssetManifest? manifest;

  @override
  Widget build(BuildContext context) {
    final urgent = view.fraction < 0.25;
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: urgent ? const Color(0xFFB71C1C) : const Color(0xDD37474F),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(view.label,
                  style: const TextStyle(color: Colors.white, fontSize: 11)),
              const SizedBox(width: 4),
              for (final icon in view.icons)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: _KitchenHudState._sheetIcon(
                      manifest?.itemsForSprite(icon), icon, 16),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Container(
            width: 90,
            height: 4,
            color: Colors.white24,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: view.fraction.clamp(0.0, 1.0),
              child: Container(
                  color: urgent ? Colors.redAccent : Colors.lightGreenAccent),
            ),
          ),
        ],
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
    final src = Rect.fromLTWH(srcPos.x, srcPos.y, sheet.cellSize.toDouble(),
        sheet.cellSize.toDouble());
    final dst = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawImageRect(image, src, dst, Paint());
  }

  @override
  bool shouldRepaint(_SheetIconPainter oldDelegate) =>
      oldDelegate.name != name || oldDelegate.sheet != sheet;
}
