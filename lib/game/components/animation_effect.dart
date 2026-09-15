import 'package:flame/components.dart';

/// A shared non-character animation rendered at a world position.
///
/// Station effects loop while their interaction is active. Sprint wind is
/// managed by the player movement loop and is removed when sprinting stops.
class GameAnimationEffect extends SpriteAnimationComponent {
  GameAnimationEffect({
    required this.effectId,
    required SpriteAnimation animation,
    required Vector2 position,
    bool mirrorX = false,
    this.effectPriority = 1,
    double angle = 0,
  }) : super(
          animation: animation,
          position: position,
          size: Vector2.all(48),
          scale: Vector2(mirrorX ? -1 : 1, 1),
          anchor: Anchor.center,
          angle: angle,
          priority: effectPriority,
        );

  final String effectId;
  final int effectPriority;
}
