import 'package:flutter_test/flutter_test.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/game/level/level_loader.dart';
import 'package:chaos_kitchen/game/level/grid.dart';
import 'package:chaos_kitchen/game/recipes.dart';

void main() {
  test('new dish items expose the generated sprites and playable recipes', () {
    expect(Item.ingredient(ItemKind.ramen).spriteName, 'dish_ramen');
    expect(Item.ingredient(ItemKind.sushi).spriteName, 'dish_sushi');
    expect(Item.ingredient(ItemKind.pizza).spriteName, 'dish_pizza');

    expect(Recipes.byId('ramen'), same(Recipes.ramen));
    expect(Recipes.byId('sushi'), same(Recipes.sushi));
    expect(Recipes.byId('pizza'), same(Recipes.pizza));
    expect(isPlatable(ItemKind.ramen), isTrue);
    expect(isPlatable(ItemKind.sushi), isTrue);
    expect(isPlatable(ItemKind.pizza), isTrue);
  });

  test('Dishes Kitchen includes one source station for every new dish', () {
    final level = Levels.world1.firstWhere((l) => l.id == '1-5');
    final loaded = LevelLoader.load(level);

    expect(level.name, 'Dishes Kitchen');
    expect(loaded.grid.cols, 16);
    expect(loaded.grid.rows, 10);
    expect(
      loaded.stations.where((s) => s.type == TileType.dishCrateRamen),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.dishCrateSushi),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.dishCratePizza),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.dishRack),
      hasLength(1),
    );
    expect(level.orderPool, containsAll(<String>['ramen', 'sushi', 'pizza']));
  });

  testWidgets('dish crates dispense ready dishes and the rack dispenses plates',
      (tester) async {
    final game = ChaosKitchenGame(
      level: Levels.world1.firstWhere((l) => l.id == '1-5'),
      playerCount: 1,
      onFinished: (_) {},
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(GameWidget<ChaosKitchenGame>(game: game));
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });

    final player = game.players.single;
    final ramen = game.levelData.stationAt(1, 1)!;
    final rack = game.levelData.stationAt(2, 3)!;
    player.position = game.grid.tileCenter(1, 0) +
        Vector2(
          ChaosKitchenGame.worldOffsetX,
          ChaosKitchenGame.worldOffsetY,
        );
    player.facing = Vector2(0, 1);

    await tester.tap(find.byType(GameWidget<ChaosKitchenGame>));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(0.016);

    expect(player.held?.kind, ItemKind.ramen);

    player.held = null;
    player.position = game.grid.tileCenter(2, 2) +
        Vector2(
          ChaosKitchenGame.worldOffsetX,
          ChaosKitchenGame.worldOffsetY,
        );
    player.facing = Vector2(0, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(0.016);

    expect(player.held?.isPlate, isTrue);
    expect(rack.type, TileType.dishRack);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
  });
}
