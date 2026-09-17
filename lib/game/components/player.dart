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
    required this.sprintKey,
  });

  final LogicalKeyboardKey up;
  final LogicalKeyboardKey down;
  final LogicalKeyboardKey left;
  final LogicalKeyboardKey right;
  final LogicalKeyboardKey interact;
  final LogicalKeyboardKey throwKey;
  final LogicalKeyboardKey sprintKey;

  static const p1 = ControlScheme(
    up: LogicalKeyboardKey.keyW,
    down: LogicalKeyboardKey.keyS,
    left: LogicalKeyboardKey.keyA,
    right: LogicalKeyboardKey.keyD,
    interact: LogicalKeyboardKey.space,
    throwKey: LogicalKeyboardKey.shiftLeft,
    sprintKey: LogicalKeyboardKey.altLeft,
  );

  static const p2 = ControlScheme(
    up: LogicalKeyboardKey.arrowUp,
    down: LogicalKeyboardKey.arrowDown,
    left: LogicalKeyboardKey.arrowLeft,
    right: LogicalKeyboardKey.arrowRight,
    interact: LogicalKeyboardKey.controlRight,
    throwKey: LogicalKeyboardKey.shiftRight,
    sprintKey: LogicalKeyboardKey.altRight,
  );
}

/// Resolves the requested facing to the animation row stored on disk.
///
/// Character sheets only need one horizontal side: right-facing animation
/// rows reuse the left-facing row and are mirrored during rendering.
String characterAnimationNameFor(
  String requested, {
  Iterable<String>? available,
}) {
  final resolved = requested.endsWith('_right')
      ? '${requested.substring(0, requested.length - 6)}_left'
      : requested;
  if (available == null || available.contains(resolved)) return resolved;

  if (resolved.startsWith('walk_')) {
    final idle = 'idle_${resolved.substring(5)}';
    if (available.contains(idle)) return idle;
  }
  return resolved;
}

bool characterNeedsHorizontalMirror(String requested) =>
    requested.endsWith('_right');

/// Accent colour per lobby slot (matches the multiplayer lobby UI).
const List<Color> kPlayerColors = <Color>[
  Color(0xFF42A5F5), // blue
  Color(0xFFEF5350), // red
  Color(0xFF66BB6A), // green
  Color(0xFFFFCA28), // amber
  Color(0xFFAB47BC), // purple
  Color(0xFF26C6DA), // cyan
];

/// A kitchen character. Pure presentation + state; movement, collision and interaction
/// are resolved by [ChaosKitchenGame] so all logic lives in one place.
class Player extends SpriteAnimationComponent
    with HasGameReference<ChaosKitchenGame> {
  Player({
    required this.playerIndex,
    required this.controls,
    required this.characterId,
    int? playerId,
    this.isLocal = true,
  }) : playerId = playerId ?? playerIndex;

  final int playerIndex; // slot index (0..5)
  final int playerId; // lobby id (host = 0)
  final bool isLocal; // driven by this device's input
  final ControlScheme controls;
  final String characterId;

  static const double speed = 115; // px / s
  static const double sprintSpeed = 180; // px / s
  static const double hitRadius = 11; // half-extent of the collision box

  Item? held;
  Vector2 facing = Vector2(0, 1); // last non-zero move direction (unit)
  bool moving = false;
  bool sprinting = false;

  String _animName = 'idle_down';

  /// The animation row currently selected (e.g. `idle_right`). Right-facing
  /// rows are stored as left rows and mirrored at render time.
  String get animationName => _animName;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    size = Vector2.all(48);
    anchor = Anchor.center;
    final sheet = game.manifest.characters[characterId];
    final anims = sheet?.animations;
    if (anims != null && anims.isNotEmpty) {
      animation = _animationFor(anims, _animName);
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

  /// Facing snapped to a cardinal axis. Diagonal facing is resolved toward
  /// the horizontal component so interaction / throwing are deterministic.
  Vector2 get facingCardinal {
    if (facing.x != 0 && facing.x.abs() >= facing.y.abs()) {
      return Vector2(facing.x.sign, 0);
    }
    if (facing.y != 0) return Vector2(0, facing.y.sign);
    return Vector2(0, 1);
  }

  /// Tile the player is facing (for station interaction).
  List<int> get facingTile {
    final g = gridPos;
    final f = facingCardinal;
    return [g[0] + f.x.toInt(), g[1] + f.y.toInt()];
  }

  String _directionSuffix() {
    final f = facingCardinal;
    if (f.x != 0) {
      return f.x < 0 ? 'left' : 'right';
    }
    return f.y < 0 ? 'up' : 'down';
  }

  @override
  void update(double dt) {
    super.update(dt);
    final name = (moving ? 'walk_' : 'idle_') + _directionSuffix();
    if (name != _animName) {
      _animName = name;
      final anims = game.manifest.characters[characterId]?.animations;
      final next = anims == null ? null : _animationFor(anims, name);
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
        Paint()..color = kPlayerColors[playerIndex % kPlayerColors.length],
      );
    } else if (characterNeedsHorizontalMirror(_animName)) {
      canvas.save();
      canvas.translate(size.x, 0);
      canvas.scale(-1, 1);
      super.render(canvas);
      canvas.restore();
    } else {
      super.render(canvas);
    }

    // Held item floats above the character's head.
    final heldItem = held;
    if (heldItem != null) {
      final sheet = game.manifest.spriteSheetFor(heldItem.spriteName);
      final topLeft = Vector2(size.x / 2 - 12, -18);
      if (sheet != null && sheet.image != null) {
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

  SpriteAnimation? _animationFor(
      Map<String, SpriteAnimation> animations, String requested) {
    final resolved = characterAnimationNameFor(
      requested,
      available: animations.keys,
    );
    return animations[resolved] ??
        (animations.isEmpty ? null : animations.values.first);
  }
}
