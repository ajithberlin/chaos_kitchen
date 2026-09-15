import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flutter/services.dart';

import '../chaos_kitchen_game.dart';
import '../level/grid.dart';
import 'item.dart';

/// Keyboard bindings for one player (GDD 3).
class ControlScheme {
  const ControlScheme({
    required this.up,
    required this.down,
    required this.left,
    required this.right,
    required this.interact,
    required this.throwKey,
  });

  final LogicalKeyboardKey up;
  final LogicalKeyboardKey down;
  final LogicalKeyboardKey left;
  final LogicalKeyboardKey right;
  final LogicalKeyboardKey interact;
  final LogicalKeyboardKey throwKey;

  static const p1 = ControlScheme(
    up: LogicalKeyboardKey.keyW,
    down: LogicalKeyboardKey.keyS,
    left: LogicalKeyboardKey.keyA,
    right: LogicalKeyboardKey.keyD,
    interact: LogicalKeyboardKey.space,
    throwKey: LogicalKeyboardKey.shiftLeft,
  );

  static const p2 = ControlScheme(
    up: LogicalKeyboardKey.arrowUp,
    down: LogicalKeyboardKey.arrowDown,
    left: LogicalKeyboardKey.arrowLeft,
    right: LogicalKeyboardKey.arrowRight,
    interact: LogicalKeyboardKey.controlRight,
    throwKey: LogicalKeyboardKey.shiftRight,
  );
}

/// A chef. Pure presentation + state; movement, collision and interaction
/// are resolved by [ChaosKitchenGame] so all logic lives in one place.
class Player extends SpriteAnimationComponent
    with HasGameRef<ChaosKitchenGame> {
  Player({
    required this.playerIndex,
    required this.controls,
    required this.chefId,
  });

  final int playerIndex; // 0 or 1
  final ControlScheme controls;
  final String chefId; // 'chef1' / 'chef2'

  static const double speed = 115; // px / s
  static const double hitRadius = 11; // half-extent of the collision box

  Item? held;
  Vector2 facing = Vector2(0, 1); // last non-zero move direction (unit)
  bool moving = false;

  String _animName = 'idle_down';

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    size = Vector2.all(48);
    anchor = Anchor.center;
    final sheet = gameRef.manifest.characters[chefId];
    final anims = sheet?.animations;
    if (anims != null && anims.isNotEmpty) {
      animation = anims[_animName] ?? anims.values.first;
    }
  }

  /// Current logical grid tile under the player's centre.
  List<int> get gridPos {
    final lx = position.x - ChaosKitchenGame.worldOffsetX;
    final ly = position.y - ChaosKitchenGame.worldOffsetY;
    return [
      (lx / Grid.tileSize).floor(),
      (ly / Grid.tileSize).floor(),
    ];
  }

  /// Tile the player is facing (for station interaction).
  List<int> get facingTile {
    final g = gridPos;
    final fx = facing.x.abs() > facing.y.abs() ? facing.x.sign.toInt() : 0;
    final fy = facing.x.abs() > facing.y.abs() ? 0 : facing.y.sign.toInt();
    return [g[0] + fx, g[1] + fy];
  }

  String _directionSuffix() {
    if (facing.x.abs() > facing.y.abs()) {
      return facing.x < 0 ? 'left' : 'right';
    }
    return facing.y < 0 ? 'up' : 'down';
  }

  @override
  void update(double dt) {
    super.update(dt);
    final name =
        (moving ? 'walk_' : 'idle_') + _directionSuffix();
    if (name != _animName) {
      _animName = name;
      final anims = gameRef.manifest.characters[chefId]?.animations;
      final next = anims?[name];
      if (next != null) animation = next;
    }
  }

  @override
  int get priority => 10;

  @override
  void render(Canvas canvas) {
    // Fallback body when the character sheet failed to load.
    if (animation == null) {
      canvas.drawRect(
        Rect.fromCenter(
          center: (size / 2).toOffset(),
          width: 24,
          height: 24,
        ),
        Paint()
          ..color = playerIndex == 0
              ? const Color(0xFF42A5F5)
              : const Color(0xFFEF5350),
      );
    } else {
      super.render(canvas);
    }

    // Held item floats above the chef's head.
    final heldItem = held;
    if (heldItem != null) {
      final sheet = gameRef.manifest.items;
      final topLeft = Vector2(size.x / 2 - 12, -18);
      if (sheet.image != null) {
        sheet
            .sprite(heldItem.spriteName)
            .render(canvas, position: topLeft, size: Vector2.all(24));
      } else {
        canvas.drawRect(
          Rect.fromLTWH(topLeft.x, topLeft.y, 24, 24),
          Paint()..color = const Color(0xFFFFF176),
        );
      }
    }
  }
}
