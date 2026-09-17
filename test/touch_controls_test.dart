import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/ui/pixel_ui.dart';
import 'package:chaos_kitchen/ui/touch_controls.dart';

void main() {
  testWidgets('touch controls expose a joystick and action buttons',
      (tester) async {
    final game = ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: 1,
      onFinished: (_) {},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 512,
          height: 384,
          child: TouchControls(game: game),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Move'), findsOneWidget);
    expect(find.bySemanticsLabel('Interact'), findsOneWidget);
    expect(find.bySemanticsLabel('Sprint'), findsOneWidget);
    expect(find.bySemanticsLabel('Throw'), findsOneWidget);
    expect(find.byType(PixelFrame), findsNothing);
    expect(find.byType(PixelSticker), findsNWidgets(3));
  });

  testWidgets('pushing the joystick moves the real player', (tester) async {
    final game = ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: 1,
      onFinished: (_) {},
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(
        SizedBox(
          width: 512,
          height: 384,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                GameWidget(game: game),
                TouchControls(game: game),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await game.toBeLoaded();
      await game.ready();
    });

    final player = game.players.single;
    final startX = player.position.x;
    final joystick = find.bySemanticsLabel('Move');
    final gesture = await tester.startGesture(
      tester.getCenter(joystick) + const Offset(42, 0),
    );
    game.update(0.1);

    expect(player.position.x, greaterThan(startX));
    await gesture.up();
  });
}
