import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/order.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/components/thrown_item.dart';
import 'package:chaos_kitchen/game/components/station.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/registry/tile_def.dart';

Future<ChaosKitchenGame> mount(WidgetTester tester) async {
  final game = ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: 1,
      onFinished: (_) {});
  await tester.runAsync(() async {
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await game.toBeLoaded();
    await game.ready();
  });
  return game;
}

void face(ChaosKitchenGame game, Station station) {
  final p = game.players.first;
  for (final d in [
    [0, 1],
    [0, -1],
    [1, 0],
    [-1, 0]
  ]) {
    final x = station.gx + d[0], y = station.gy + d[1];
    if (!game.grid.walkable(x, y)) continue;
    p.position = game.grid.tileCenter(x, y);
    p.facing = Vector2(-d[0].toDouble(), -d[1].toDouble());
    return;
  }
  fail('Station has no usable side');
}

void interact(ChaosKitchenGame game, Station station, [double dt = .016]) {
  game.setTouchKey(LogicalKeyboardKey.space, false);
  game.update(.016);
  face(game, station);
  game.setTouchKey(LogicalKeyboardKey.space, true);
  game.update(dt);
  game.setTouchKey(LogicalKeyboardKey.space, false);
  game.update(.016);
}

void main() {
  testWidgets('the rack visibly changes at two, one, and zero clean plates',
      (tester) async {
    final game = await mount(tester);
    final rack = game.stations.firstWhere((s) =>
        s.behavior is DispenserBehavior &&
        (s.behavior as DispenserBehavior).item == 'plate');
    final renderer = game.world.children.whereType<KitchenRenderer>().single;
    final at = game.projection.center(rack.gx, rack.gy);

    Future<List<int>> drawStock() async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)..translate(14 - at.dx, 37 - at.dy);
      renderer.render(canvas);
      final picture = recorder.endRecording();
      final image = await picture.toImage(28, 21);
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      image.dispose();
      picture.dispose();
      return bytes;
    }

    await tester.runAsync(() async {
      final plates = <List<int>>[];
      for (var clean = 2; clean >= 0; clean--) {
        game.plates.takeClean();
        expect(game.plates.cleanCount, clean);
        plates.add(await drawStock());
      }
      expect(plates[0], isNot(orderedEquals(plates[1])));
      expect(plates[1], isNot(orderedEquals(plates[2])));
    });
  });

  testWidgets('partial serves cannot farm score or completed dishes',
      (tester) async {
    final game = await mount(tester);
    game.orders.active.clear();
    game.orders.active
        .add(Order(ContentDatabase.instance!.recipes.byId('burger')));
    final partial = game.orders.serve(['bun']);
    expect(game.scoring.applyServe(partial, 70), 0);
    expect(game.orders.completedDishes, 0);
    expect(game.orders.active, hasLength(1));
    game.orders.serve(['bun', 'patty_cooked']);
    expect(game.orders.completedDishes, 1);
    game.orders.serve(['bun', 'patty_cooked']);
    expect(game.orders.completedDishes, 1);
  });

  testWidgets('late orders cancel at the buzzer without penalties',
      (tester) async {
    final game = await mount(tester);
    game.scoring.score = 80;
    game.orders.active.add(
        Order(ContentDatabase.instance!.recipes.byId('salad'))..timeLeft = .01);
    game.elapsed = game.level.duration - .01;
    game.update(.02);
    expect(game.finished, true);
    expect(game.scoring.score, 80);
    expect(game.orders.missedOrders, 0);
    expect(game.orders.active, isEmpty);
  });

  testWidgets('a plate landing beyond the kitchen is recovered exactly once',
      (tester) async {
    final game = await mount(tester);
    final plate = Item.plate(plateId: game.plates.takeClean());
    final thrown = ThrownItem(
        item: plate, start: Vector2(-100, -100), direction: Vector2(1, 0));
    game.landThrownItem(thrown);
    expect(game.plates.dirtyCount, 1);
    game.landThrownItem(thrown);
    expect(game.plates.dirtyCount, 1);
    expect(game.plates.cleanCount, 2);
  });

  testWidgets(
      'finite shared plates return dirty automatically and wash back into rack',
      (tester) async {
    final game = await mount(tester);
    final rack = game.stations.firstWhere((s) =>
        s.behavior is DispenserBehavior &&
        (s.behavior as DispenserBehavior).item == 'plate');
    final serving =
        game.stations.firstWhere((s) => s.behavior is ServingBehavior);
    final sink = game.stations.firstWhere((s) =>
        s.behavior is ProcessorBehavior &&
        (s.behavior as ProcessorBehavior).produces.containsKey('plate_dirty'));
    final p = game.players.first;
    for (var i = 0; i < 3; i++) {
      interact(game, rack);
      expect(p.held?.isPlate, isTrue);
      p.held!.plateContents.add('tomato_chopped');
      game.orders.active
          .add(Order(ContentDatabase.instance!.recipes.byId('salad')));
      interact(game, serving);
      expect(p.held, isNull,
          reason: 'Serving sends the dirty plate straight to the washer');
    }
    interact(game, rack);
    expect(p.held, isNull, reason: 'All three plates are waiting to be washed');
    interact(game, sink, .5);
    expect(p.held, isNull);
    interact(game, rack);
    expect(p.held, isNull,
        reason: 'Half washing a plate cannot replenish stock');
    interact(game, sink, .6);
    interact(game, rack);
    expect(p.held?.isPlate, isTrue);
    expect(p.held?.dirty, isFalse);
  });

  testWidgets('trash cannot clean a used plate', (tester) async {
    final game = await mount(tester);
    final rack = game.stations.firstWhere((s) =>
        s.behavior is DispenserBehavior &&
        (s.behavior as DispenserBehavior).item == 'plate');
    final trash = game.stations.firstWhere((s) => s.behavior is TrashBehavior);
    interact(game, rack);
    game.players.first.held!.plateContents.add('tomato_chopped');
    interact(game, trash);
    expect(game.players.first.held!.dirty, isTrue);
    expect(game.players.first.held!.plateContents, isEmpty);
  });
}
