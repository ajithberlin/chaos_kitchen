import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/player.dart';
import 'package:chaos_kitchen/game/content_loader.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/systems/profile_settings_service.dart';
import 'package:chaos_kitchen/net/net_config.dart';
import 'package:chaos_kitchen/ui/game_screen.dart';

void main() {
  test('right-facing characters reuse the left animation and mirror it', () {
    expect(characterAnimationNameFor('idle_right'), 'idle_left');
    expect(characterAnimationNameFor('walk_down_right'), 'walk_down_left');
    expect(characterNeedsHorizontalMirror('idle_up_right'), isTrue);
    expect(characterNeedsHorizontalMirror('walk_left'), isFalse);
  });

  test('idle-only sheets reuse the matching idle row for walking', () {
    expect(
      characterAnimationNameFor(
        'walk_right',
        available: const ['idle_down', 'idle_left', 'idle_up'],
      ),
      'idle_left',
    );
  });

  const directions = {
    'down': (1.0, 1.0),
    'down_left': (0.0, 1.0),
    'left': (-1.0, 1.0),
    'up_left': (-1.0, 0.0),
    'up': (-1.0, -1.0),
    'up_right': (0.0, -1.0),
    'right': (1.0, -1.0),
    'down_right': (1.0, 0.0),
  };

  for (final avatar in ChefAvatar.values) {
    testWidgets('${avatar.id} selection plays all eight idle and walk cycles',
        (tester) async {
      final profile = ProfileSettingsService.instance;
      final previousAvatar = profile.avatar;
      addTearDown(() => profile.setAvatar(previousAvatar));
      profile.setAvatar(avatar);
      expect(networkCharacter(avatar.id, 0), avatar.id);

      late ChaosKitchenGame game;
      await tester.runAsync(() async {
        await loadGameContent();
        await tester.pumpWidget(MaterialApp(
          home: GameScreen(
            level: ContentDatabase.instance!.levels.byId('1-1'),
            playerCount: 2,
          ),
        ));
        game = tester
            .widget<GameWidget<ChaosKitchenGame>>(
                find.byType(GameWidget<ChaosKitchenGame>))
            .game!;
        await tester.pump();
        await game.toBeLoaded();
        await game.ready();
      });

      final player = game.players.first;
      expect(player.characterId, avatar.id);
      expect(game.players.last.characterId, isNot(avatar.id));
      final sheet = game.manifest.characters[avatar.id]!;
      for (final entry in directions.entries) {
        final (dx, dy) = entry.value;
        final stick = Vector2(dx - dy, (dx + dy) / 2)
          ..normalize()
          ..scale(0.7);
        game.setJoystick(stick);
        game.update(1 / 60);
        game.update(1 / 60);
        final walk = 'walk_${entry.key}';
        expect(player.animationName, walk);
        expect(player.animation,
            same(sheet.animations[characterAnimationNameFor(walk)]));

        game.setJoystick(Vector2.zero());
        game.update(1 / 60);
        game.update(1 / 60);
        final idle = 'idle_${entry.key}';
        expect(player.animationName, idle);
        expect(player.animation,
            same(sheet.animations[characterAnimationNameFor(idle)]));
      }
      expect(sheet.animations, hasLength(10));
      for (final MapEntry(key: row, value: animation)
          in sheet.animations.entries) {
        expect(animation.frames, hasLength(4), reason: row);
        expect(
            animation.frames.map((frame) => frame.sprite.srcPosition.x).toSet(),
            hasLength(4),
            reason: row);
      }
    });
  }
}
