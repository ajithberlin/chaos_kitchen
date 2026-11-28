import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/components/order.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';

/// The serving window is the "pass": it only accepts a plated dish. These
/// tests lock in clear feedback for every rejected attempt.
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

  /// Stands the chef at (12,3) facing the serving window at (13,3).
  void faceWindow(ChaosKitchenGame game) {
    final player = game.players.single;
    player.position = game.grid.tileCenter(12, 3) +
        Vector2(ChaosKitchenGame.worldOffsetX, ChaosKitchenGame.worldOffsetY);
    player.facing = Vector2(1, 0);
  }

  Future<void> tapInteract(WidgetTester tester, ChaosKitchenGame game) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    game.update(1 / 60);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
  }

  testWidgets('serving an ingredient is rejected with a hint', (tester) async {
    final game = await loadGame(tester);
    faceWindow(game);
    final player = game.players.single;
    player.held = Item.ingredient('tomato_raw');

    await tapInteract(tester, game);

    expect(game.hud.value.message, 'Plate the food first!');
    expect(player.held?.itemId, 'tomato_raw');
  });

  testWidgets('serving an empty plate is rejected with a hint', (tester) async {
    final game = await loadGame(tester);
    faceWindow(game);
    game.players.single.held = Item.plate();

    await tapInteract(tester, game);

    expect(game.hud.value.message, 'Add food to the plate!');
  });

  testWidgets('serving a dirty plate is rejected with a hint', (tester) async {
    final game = await loadGame(tester);
    faceWindow(game);
    final plate = Item.plate()..dirty = true;
    game.players.single.held = plate;

    await tapInteract(tester, game);

    expect(game.hud.value.message, 'Wash that plate first!');
  });

  testWidgets('serving a matching plated dish scores', (tester) async {
    final game = await loadGame(tester);
    faceWindow(game);
    game.orders.active
        .add(Order(ContentDatabase.instance!.recipes.byId('salad')));
    final plate = Item.plate(plateId: game.plates.takeClean())
      ..plateContents.add('tomato_chopped');
    game.players.single.held = plate;

    await tapInteract(tester, game);

    expect(game.scoring.combo, 1);
    expect(game.hud.value.message, startsWith('PERFECT!'));
    expect(game.players.single.held, isNull);
    expect(game.plates.dirtyCount, 1);
    expect(game.orders.completedDishes, 1);
    expect(game.orders.active, isEmpty);
  });

  testWidgets('a served customer stays for pickup before walking away',
      (tester) async {
    final game = await loadGame(tester);
    final renderer = game.world.children.whereType<KitchenRenderer>().single;
    game.elapsed = game.level.duration - 5;
    game.orders.active.add(
      Order(ContentDatabase.instance!.recipes.byId('salad'), id: 1),
    );
    for (var i = 0; i < 15; i++) {
      game.update(1 / 60);
    }
    expect(renderer.visibleCustomers, 1);

    faceWindow(game);
    game.players.single.held = Item.plate(plateId: game.plates.takeClean())
      ..plateContents.add('tomato_chopped');
    await tapInteract(tester, game);
    for (var i = 0; i < 57; i++) {
      game.update(1 / 60);
    }
    expect(game.orders.active, isEmpty);
    expect(renderer.visibleCustomers, 1, reason: 'Customer is carrying food');
    for (var i = 0; i < 36; i++) {
      game.update(1 / 60);
    }
    expect(renderer.visibleCustomers, 0, reason: 'Customer finished leaving');
  });
}
