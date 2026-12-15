import 'dart:math' as math;
import 'dart:ui';

/// All coordinates are projected world pixels. Footfalls stay on the floor
/// while the chef and camera move away.
class SprintTrail {
  final _steps = <({Offset at, double born, int side})>[];
  final _paint = Paint()..isAntiAlias = false;
  double _clock = 0;
  double _nextStep = 0;
  double _lastMove = double.negativeInfinity;
  int _side = 1;
  Offset direction = Offset.zero;
  double strength = 0;

  bool get hasDust => _steps.isNotEmpty;

  void update(double dt, Offset from, Offset to,
      {required bool sprinting, required bool client}) {
    _clock += dt;
    _steps.removeWhere((step) => _clock - step.born >= .24);
    final delta = to - from;
    final distance = delta.distance;
    // Skip spawn and position corrections larger than a chef.
    final moved = distance > .01 && distance < 48;
    if (sprinting && moved) {
      direction = delta / distance;
      _lastMove = _clock;
      if (_clock >= _nextStep || strength == 0) {
        _side = -_side;
        _steps.add((at: from, born: _clock, side: _side));
        _nextStep = _clock + .14;
      }
    }
    // A client can render several frames between host snapshots.
    final active = sprinting && (moved || (client && _clock - _lastMove < .1));
    strength = (strength + (active ? dt / .075 : -dt / .12)).clamp(0.0, 1.0);
  }

  void render(Canvas canvas, Offset foot) {
    for (final step in _steps) {
      final t = (_clock - step.born) / .24;
      final center = step.at.translate(step.side * (4 + 4 * t), -5 * t);
      final radius = (2 + 1.5 * math.sin(math.pi * t) - 2 * t).round();
      if (radius == 0) continue;
      final x = center.dx.roundToDouble();
      final y = center.dy.roundToDouble();
      void block(double dx, double dy, double w, double h, Color color) {
        canvas.drawRect(Rect.fromLTWH(x + dx, y + dy, w, h),
            _paint..color = color.withValues(alpha: (1 - t * t) * .94));
      }

      final r = radius.toDouble();
      block(-r - 1, 0, 2 * r + 2, r, const Color(0xffbe8259));
      block(-r, -r, 2 * r, 2 * r, const Color(0xffffefd1));
      block(1 - r, -r - 1, r, r, const Color(0xfffff9df));
      block(r * step.side - 1, -r, r, r + 1, const Color(0xfffff9df));
      block((r + 2) * step.side, -r - 2, 2, 2, const Color(0xfffff9df));
    }
    if (strength == 0) return;
    // Stagger three short, stepped glints behind the silhouette.
    final normal = Offset(-direction.dy, direction.dx);
    final origin = foot.translate(0, -18);
    for (var i = 0; i < 3; i++) {
      final phase = (_clock * 4 + i / 3) % 1;
      final pulse = math.sin(math.pi * phase) * strength;
      final start =
          origin + normal * ((i - 1) * 10.0) - direction * (7 + phase * 13);
      final length = ((i == 1 ? 18 : 12) * pulse).round();
      _paint.color = const Color(0xfffffdf0).withValues(alpha: .95 * pulse);
      for (var j = 0; j < length; j++) {
        final point = start - direction * j.toDouble();
        final width = j < length * .45 ? 2.0 : 1.0;
        canvas.drawRect(
            Rect.fromLTWH(point.dx.roundToDouble(), point.dy.roundToDouble(),
                width, width),
            _paint);
      }
    }
  }
}
