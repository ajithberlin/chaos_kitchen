import 'dart:convert';
import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/animation_effect.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/components/player.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';

const _chefIds = ['cat', 'dog', 'raccoon', 'chicken', 'human'];
const _effectIds = [
  'knife_cutting',
  'wash_bubbles',
  'sprint_wind',
  'dirt_sprint',
];

Future<ChaosKitchenGame> _loadGame(WidgetTester tester) async {
  final game = ChaosKitchenGame(
    level: ContentDatabase.instance!.levels.byId('1-1'),
    playerCount: 1,
    onFinished: (_) {},
  );
  await tester.runAsync(() async {
    await tester.pumpWidget(GameWidget<ChaosKitchenGame>(game: game));
    await tester.pump();
    await game.toBeLoaded();
    await game.ready();
  });
  await tester.tap(find.byType(GameWidget<ChaosKitchenGame>));
  return game;
}

void main() {
  test('chef sheets include cardinal and diagonal rows for both cycles', () {
    for (final id in _chefIds) {
      final json = jsonDecode(
        File('assets/images/characters/$id.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(json['cell'], [48, 48]);
      expect(json['frames_per_row'], 4);
      expect(json['rows'], [
        'idle_down',
        'idle_left',
        'idle_up',
        'walk_down',
        'walk_left',
        'walk_up',
        'idle_down_left',
        'idle_up_left',
        'walk_down_left',
        'walk_up_left',
      ]);
    }
  });

  test('shared effects have standalone four-frame contracts', () {
    for (final id in _effectIds) {
      final json = jsonDecode(
        File('assets/images/effects/$id.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(json['cell'], [48, 48]);
      expect(json['frames_per_row'], 4);
      expect(json['rows'], [id]);
    }
  });

  test('sprint uses separate modifier keys', () {
    expect(ControlScheme.p1.sprintKey, LogicalKeyboardKey.altLeft);
    expect(ControlScheme.p2.sprintKey, LogicalKeyboardKey.altRight);
  });

  testWidgets('manifest loads shared effect animations', (tester) async {
    final game = await _loadGame(tester);

    expect(game.manifest.effects.keys, containsAll(_effectIds));
    for (final id in _effectIds) {
      final animation = game.manifest.effects[id]!.animation;
      expect(animation, isNotNull);
      expect(animation!.frames, hasLength(4));
    }
  });

  testWidgets('cutting and washing use independent station effects',
      (tester) async {
    final game = await _loadGame(tester);
    final player = game.players.single;
    final board = game.levelData.stationAt(2, 3)!;
    final sink = game.levelData.stationAt(13, 8)!;

    player.position = game.grid.tileCenter(1, 3) +
        Vector2(ChaosKitchenGame.worldOffsetX, ChaosKitchenGame.worldOffsetY);
    player.facing = Vector2(1, 0);
    board.item = Item.ingredient('tomato_raw');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(0.016);
    game.update(0.016);
    game.update(0.016);
    expect(
      game.world.children
          .whereType<GameAnimationEffect>()
          .map((effect) => effect.effectId),
      contains('knife_cutting'),
    );
    final cuttingEffect = game.world.children
        .whereType<GameAnimationEffect>()
        .firstWhere((effect) => effect.effectId == 'knife_cutting');
    expect(cuttingEffect.isFlippedHorizontally, isTrue);

    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    game.update(0.016);
    player.position = game.grid.tileCenter(12, 8) +
        Vector2(ChaosKitchenGame.worldOffsetX, ChaosKitchenGame.worldOffsetY);
    player.facing = Vector2(1, 0);
    player.held = Item.plate(plateId: game.plates.takeClean())..dirty = true;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(0.016);
    game.update(0.016);
    game.update(0.016);
    expect(
      game.world.children
          .whereType<GameAnimationEffect>()
          .map((effect) => effect.effectId),
      contains('wash_bubbles'),
    );
    expect(game.plates.washingCount, 1);
    expect(sink.progress, greaterThan(0));
  });

  testWidgets('sprinting moves faster and shows dirt with wind behind',
      (tester) async {
    final game = await _loadGame(tester);
    final player = game.players.single;
    player.position = game.grid.tileCenter(2, 5) +
        Vector2(ChaosKitchenGame.worldOffsetX, ChaosKitchenGame.worldOffsetY);
    final startX = player.position.x;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    game.update(0.1);

    expect(player.sprinting, isTrue);
    expect(player.position.x - startX, closeTo(Player.sprintSpeed * 0.1, 0.01));
    game.update(0.016);
    expect(
      game.world.children
          .whereType<GameAnimationEffect>()
          .map((effect) => effect.effectId),
      contains('sprint_wind'),
    );
    expect(
      game.world.children
          .whereType<GameAnimationEffect>()
          .map((effect) => effect.effectId),
      contains('dirt_sprint'),
    );
    final sprintEffects =
        game.world.children.whereType<GameAnimationEffect>().toList();
    final wind =
        sprintEffects.firstWhere((effect) => effect.effectId == 'sprint_wind');
    final dirt =
        sprintEffects.firstWhere((effect) => effect.effectId == 'dirt_sprint');
    expect(wind.effectPriority, lessThan(dirt.effectPriority));
    expect(wind.effectPriority, lessThan(player.priority));
    expect(dirt.position.x, closeTo(player.position.x, 0.01));
    expect(dirt.position.y, closeTo(player.position.y + 8, 0.01));

    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    game.update(0.016);
    game.update(0.016);
    expect(player.sprinting, isFalse);
    expect(
      game.world.children
          .whereType<GameAnimationEffect>()
          .map((effect) => effect.effectId),
      isNot(contains('sprint_wind')),
    );
  });
}
