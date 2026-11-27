import 'dart:ui';

import 'package:flame/components.dart';

import '../chaos_kitchen_game.dart';
import '../level/grid.dart';
import 'item.dart';

/// A thrown item arcs 2 tiles in the player's facing direction (GDD 4.9),
/// then lands on a counter (if empty) or on the floor.
class ThrownItem extends PositionComponent
    with HasGameReference<ChaosKitchenGame> {
  ThrownItem({
    required this.item,
    required Vector2 start,
    required this.direction,
  }) {
    position = start;
    size = Vector2.all(28);
    anchor = Anchor.center;
  }

  final Item item;

  /// Unit vector (axis-aligned) of flight.
  final Vector2 direction;

  static const double speed = 240; // px / s
  static const double range = Grid.tileSize * 2.0;

  double _travelled = 0;

  double get heightAboveGround {
    final phase = (_travelled / range).clamp(0.0, 1.0);
    return 12 + 80 * phase * (1 - phase);
  }

  @override
  int get priority => 8;

  @override
  void update(double dt) {
    super.update(dt);
    final step = speed * dt;
    _travelled += step;
    position += direction * step;

    final hitWall = !game.isPixelFree(position.x, position.y);
    if (_travelled >= range || hitWall) {
      if (hitWall) position -= direction * step;
      game.landThrownItem(this);
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final sheet = game.manifest.spriteSheetFor(item.spriteName);
    if (sheet != null && sheet.image != null) {
      sheet
          .sprite(item.spriteName)
          .render(canvas, position: Vector2.zero(), size: size);
    } else {
      canvas.drawRect(
        Rect.fromLTWH(2, 2, size.x - 4, size.y - 4),
        Paint()..color = const Color(0xFFFFCC80),
      );
    }
  }
}
