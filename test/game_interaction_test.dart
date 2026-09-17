import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';

void main() {
  testWidgets('interact combines a prepared food with a held plate',
      (tester) async {
    final game = ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: 1,
      onFinished: (_) {},
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(GameWidget(game: game));
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });

    final player = game.players.single;
    final station = game.levelData.stationAt(7, 2)!;
    player.position = game.grid.tileCenter(6, 2) +
        Vector2(
          ChaosKitchenGame.worldOffsetX,
          ChaosKitchenGame.worldOffsetY,
        );
    player.facing = Vector2(1, 0);
    player.held = Item.plate();
    station.item = Item.ingredient('tomato_chopped');

    await tester.tap(find.byType(GameWidget<ChaosKitchenGame>));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(0.016);

    expect(player.held?.plateContents, ['tomato_chopped']);
    expect(station.item, isNull);
  });

  testWidgets('held interact combines when reaching a prepared food station',
      (tester) async {
    final game = ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: 1,
      onFinished: (_) {},
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(GameWidget(game: game));
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });

    final player = game.players.single;
    final servingWindow = game.levelData.stationAt(13, 3)!;
    final station = game.levelData.stationAt(7, 2)!;
    player.position = game.grid.tileCenter(13, 4) +
        Vector2(
          ChaosKitchenGame.worldOffsetX,
          ChaosKitchenGame.worldOffsetY,
        );
    player.facing = Vector2(0, -1);
    player.held = Item.plate();

    await tester.tap(find.byType(GameWidget<ChaosKitchenGame>));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(0.016);

    // The key is still held, but the player has moved to the food station.
    player.position = game.grid.tileCenter(6, 2) +
        Vector2(
          ChaosKitchenGame.worldOffsetX,
          ChaosKitchenGame.worldOffsetY,
        );
    player.facing = Vector2(1, 0);
    station.item = Item.ingredient('tomato_chopped');
    game.update(0.016);

    expect(player.held?.plateContents, ['tomato_chopped']);
    expect(station.item, isNull);
    expect(servingWindow.item, isNull);
  });

  testWidgets('held interact places an item after picking it up',
      (tester) async {
    final game = ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: 1,
      onFinished: (_) {},
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(GameWidget(game: game));
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });

    final player = game.players.single;
    final crate = game.levelData.stationAt(2, 2)!;
    final counter = game.levelData.stationAt(7, 2)!;
    player.position = game.grid.tileCenter(2, 1) +
        Vector2(
          ChaosKitchenGame.worldOffsetX,
          ChaosKitchenGame.worldOffsetY,
        );
    player.facing = Vector2(0, 1);

    await tester.tap(find.byType(GameWidget<ChaosKitchenGame>));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(0.016);

    expect(player.held?.itemId, 'tomato_raw');
    expect(crate.item, isNull);

    // Space is still held while the player reaches an empty counter.
    player.position = game.grid.tileCenter(6, 2) +
        Vector2(
          ChaosKitchenGame.worldOffsetX,
          ChaosKitchenGame.worldOffsetY,
        );
    player.facing = Vector2(1, 0);
    game.update(0.016);

    expect(player.held, isNull);
    expect(counter.item?.itemId, 'tomato_raw');
  });
}
