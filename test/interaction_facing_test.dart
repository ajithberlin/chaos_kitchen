import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';

/// Regression tests for interaction accuracy: the chef must target the tile
/// they are actually looking at even when moving diagonally.
void main() {
  Future<ChaosKitchenGame> loadGame(WidgetTester tester) async {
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
    await tester.pump();
    return game;
  }

  testWidgets('combine works while facing diagonally at a counter',
      (tester) async {
    final game = await loadGame(tester);
    final player = game.players.single;

    player.position = game.grid.tileCenter(6, 2) +
        Vector2(ChaosKitchenGame.worldOffsetX, ChaosKitchenGame.worldOffsetY);
    player.held = Item.plate();
    final counter = game.levelData.stationAt(7, 2)!;
    counter.item = Item.ingredient('tomato_chopped');

    // Human-like diagonal facing (holding two directions at once).
    player.facing = Vector2(1, -1)..normalize();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(1 / 60);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);

    expect(player.facingTile, [7, 2]);
    expect(player.held?.plateContents, ['tomato_chopped']);
    expect(counter.item, isNull);
  });

  testWidgets('diagonal movement keeps a cardinal facing (latest key wins)',
      (tester) async {
    final game = await loadGame(tester);
    final player = game.players.single;
    final startX = player.position.x;
    final startY = player.position.y;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    game.update(1 / 60);
    expect(player.facing.x, greaterThan(0));
    expect(player.facing.y, 0);

    // Pressing up while still holding right: facing flips to up, movement
    // stays diagonal.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    for (var i = 0; i < 12; i++) {
      game.update(1 / 60);
    }

    expect(player.facing.x, 0);
    expect(player.facing.y, lessThan(0));
    expect(player.position.x, greaterThan(startX));
    expect(player.position.y, lessThan(startY));

    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
  });
}
