import 'package:flame/game.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/level/isometric_projection.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';

void main() {
  test('diamond neighbours and joystick share an inverse projection', () {
    const iso = IsometricProjection(17, 9);
    final origin = iso.center(0, 0);
    expect(iso.center(1, 0) - origin, const Offset(32, 16));
    expect(iso.center(0, 1) - origin, const Offset(-32, 16));
    for (final screen in [
      const Offset(1, 0),
      const Offset(0, -1),
      const Offset(.3, .7)
    ]) {
      final logical = IsometricProjection.groundDirection(screen.dx, screen.dy);
      final projected = iso.project(logical.dx, logical.dy) - iso.project(0, 0);
      expect((projected - screen).distance, lessThan(1e-10));
    }
  });

  testWidgets('ferry gates reopen and wait for a chef to clear the rail',
      (tester) async {
    final game = ChaosKitchenGame(
        level: ContentDatabase.instance!.levels.byId('8-2'),
        playerCount: 2,
        onFinished: (_) {});
    await tester.runAsync(() async {
      await tester.pumpWidget(GameWidget(game: game));
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });
    final gate = game.gates.values.single;
    final center = game.grid.tileCenter(gate.col, gate.row);
    expect(game.isPixelFree(center.x, center.y), isTrue);
    game.elapsed = gate.openFor;
    expect(game.isPixelFree(center.x, center.y), isFalse);
    game.players.last.position = center.clone();
    expect(game.gateClosed(gate), isFalse);
    game.players.last.position.x += 64;
    expect(game.gateClosed(gate), isTrue);
    game.elapsed = gate.period;
    expect(game.isPixelFree(center.x, center.y), isTrue);
  });

  testWidgets('transit machinery carries food and patrons leave after service',
      (tester) async {
    final game = ChaosKitchenGame(
        level: ContentDatabase.instance!.levels.byId('9-1'),
        playerCount: 1,
        onFinished: (_) {});
    await tester.runAsync(() async {
      await tester.pumpWidget(GameWidget(game: game));
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });
    final chef = game.players.first;
    final belt = game.stationAt(6, 3)!;
    final next = game.stationAt(7, 3)!;
    final ingredient = Item.ingredient('tomato_raw');
    chef.position = game.grid.tileCenter(6, 2);
    chef.facing.setValues(0, 1);
    chef.held = ingredient;
    game.setTouchKey(chef.controls.interact, true);
    game.update(.016);
    game.setTouchKey(chef.controls.interact, false);
    expect(belt.item, same(ingredient));
    expect(chef.held, isNull);
    // An occupied destination stalls the belt without replacing either item.
    next.item = Item.ingredient('bun');
    final blocked = game.stationAt(8, 3)!;
    blocked.item = Item.ingredient('bun');
    game.stationAt(9, 3)!.item = Item.plate();
    for (var i = 0; i < 100; i++) {
      game.update(1 / 60);
    }
    expect(belt.item, same(ingredient));
    expect(next.item?.itemId, 'bun');
    next.item = null;
    game.elapsed = 20;
    final pausedAt = belt.progress;
    for (var i = 0; i < 120; i++) {
      game.update(1 / 60);
    }
    expect(belt.progress, pausedAt);
    game.elapsed = 24;
    for (var i = 0; i < 100; i++) {
      game.update(1 / 60);
    }
    expect(belt.item, isNull);
    expect(next.item, same(ingredient));

    final cart = game.carts.single;
    final start = cart.station;
    game.elapsed = 24;
    // Both snapshots and interactions resolve the moving tray via its home station.
    final point = cart.position(game.transportTime);
    final x = (point.dx / 32).floor(), y = (point.dy / 32).floor();
    expect(game.stationAt(x, y), same(start));
    chef.position = game.grid.tileCenter(x, y - 1);
    chef.facing.setValues(0, 1);
    chef.held = Item.ingredient('bun');
    game.setTouchKey(chef.controls.interact, true);
    game.update(.016);
    game.setTouchKey(chef.controls.interact, false);
    game.update(.016);
    expect(start.item?.itemId, 'bun');
    for (var i = 0; i < 360; i++) {
      game.update(1 / 60);
      if (((cart.position(game.transportTime).dx / 32).floor() - x).abs() >=
          2) {
        break;
      }
    }
    final moved = cart.position(game.transportTime);
    final endX = (moved.dx / 32).floor();
    expect(endX, isNot(x));
    chef.position = game.grid.tileCenter(endX, y - 1);
    game.setTouchKey(chef.controls.interact, true);
    game.update(.016);
    expect(chef.held?.itemId, 'bun');
    expect(start.item, isNull);
    game.setTouchKey(chef.controls.interact, false);

    final renderer = game.world.children.whereType<KitchenRenderer>().single;
    expect(renderer.visibleCustomers, greaterThan(0));
    for (final order in game.orders.active.toList()) {
      game.orders.serve(order.recipe.required);
    }
    for (var i = 0; i < 90; i++) {
      game.update(1 / 60);
    }
    expect(renderer.visibleCustomers, game.orders.active.length);
  });
}
