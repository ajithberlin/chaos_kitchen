import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/ui/game_screen.dart';
import 'package:chaos_kitchen/ui/hud.dart';
import 'package:chaos_kitchen/ui/pixel_ui.dart';

void main() {
  testWidgets('solo camera follows on touch and web, with controls clear',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    final level = ContentDatabase.instance!.levels.byId('1-1');
    final gameWidget = find.byType(GameWidget<ChaosKitchenGame>);

    late ChaosKitchenGame game;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: GameScreen(level: level, playerCount: 1),
      ));
      game = tester.widget<GameWidget<ChaosKitchenGame>>(gameWidget).game!;
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });
    game.pauseEngine();
    const sampleHud = HudState(
      score: 70,
      combo: 1,
      multiplier: 1,
      timeLeft: 87,
      duration: 120,
      orders: [
        OrderView(
            label: 'Burger', icons: ['bun', 'patty_cooked'], fraction: .9),
        OrderView(label: 'Salad', icons: ['tomato_chopped'], fraction: .8),
        OrderView(
            label: 'Deluxe',
            icons: ['bun', 'patty_cooked', 'tomato_chopped'],
            fraction: .7),
      ],
      message: '',
      levelName: 'Poppy Picnic',
    );
    game.hud.value = sampleHud;
    await tester.pump();

    Rect screenKitchen() {
      final world = game.projection.bounds;
      return Rect.fromPoints(
        game.camera.localToGlobal(Vector2(world.left, world.top)).toOffset(),
        game.camera
            .localToGlobal(Vector2(world.right, world.bottom))
            .toOffset(),
      );
    }

    Offset screenChef() {
      final chef = game.players.single;
      final foot = game.projection.project(chef.x, chef.y);
      return game.camera
          .localToGlobal(Vector2(foot.dx, foot.dy - 14))
          .toOffset();
    }

    final move = find.bySemanticsLabel('Move');
    final dash = find.bySemanticsLabel('Sprint');
    final use = find.bySemanticsLabel('Interact');
    final ticket = find.byWidgetPredicate(
        (w) => w is PixelSticker && w.source == PixelStickers.ticket);
    expect(tester.getSize(gameWidget), const Size(320, 568));
    expect(game.camera.viewfinder.zoom, greaterThan(1));
    expect(screenKitchen().left, lessThan(0));
    expect(screenKitchen().right, greaterThan(320));
    expect(screenChef().dx, closeTo(160, 1));
    expect(screenChef().dy,
        greaterThanOrEqualTo(tester.getRect(ticket.first).bottom));
    expect(screenChef().dy, lessThan(tester.getRect(move).top));
    expect(tester.getRect(move).right, lessThan(tester.getRect(dash).left));
    expect(tester.getRect(ticket.at(1)).right, lessThanOrEqualTo(312));
    expect(tester.getRect(ticket.at(2)).left, greaterThanOrEqualTo(312));

    final start = tester.getTopLeft(ticket.first).dx;
    await tester.dragFrom(
        tester.getCenter(ticket.first), const Offset(-135, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(ticket.first).dx, lessThan(start));

    final initialPosition = game.camera.viewfinder.position;
    game.setJoystick(Vector2(1, 0));
    for (var frame = 0; frame < 30; frame++) {
      game.update(1 / 60);
    }
    game.clearJoystick();
    expect(
        game.camera.viewfinder.position.x, greaterThan(initialPosition.x + 10));
    game.hud.value = sampleHud;

    tester.view.physicalSize = const Size(844, 390);
    tester.view.padding =
        const FakeViewPadding(left: 36, right: 24, bottom: 18);
    await tester.pump();
    await tester.pump();
    expect(tester.getSize(gameWidget), const Size(844, 390));
    expect(screenChef().dx, greaterThan(tester.getRect(move).right));
    expect(screenChef().dx, lessThan(tester.getRect(use).left));
    expect(screenChef().dy,
        greaterThanOrEqualTo(tester.getRect(ticket.first).bottom));
    expect(screenChef().dy, lessThan(390 - 18));
    expect(screenKitchen().height, greaterThan(390));

    tester.view.physicalSize = const Size(1024, 768);
    tester.view.padding = const FakeViewPadding();
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel('Move'), findsNothing);
    if (kIsWeb) {
      expect(game.camera.viewfinder.zoom, greaterThan(2));
      expect(screenKitchen().left, lessThan(0));
      expect(screenKitchen().right, greaterThan(1024));
      expect(screenChef().dx, closeTo(512, 1));
    } else {
      expect(screenKitchen().left, greaterThan(0));
      expect(screenKitchen().right, lessThan(1024));
    }
    expect(tester.takeException(), isNull);
  }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
}
