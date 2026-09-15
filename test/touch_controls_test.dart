import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/ui/touch_controls.dart';

void main() {
  testWidgets('touch controls expose movement and action buttons',
      (tester) async {
    final game = ChaosKitchenGame(
      level: Levels.world1.first,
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

    expect(find.bySemanticsLabel('Move up'), findsOneWidget);
    expect(find.bySemanticsLabel('Move down'), findsOneWidget);
    expect(find.bySemanticsLabel('Move left'), findsOneWidget);
    expect(find.bySemanticsLabel('Move right'), findsOneWidget);
    expect(find.bySemanticsLabel('Interact'), findsOneWidget);
    expect(find.bySemanticsLabel('Sprint'), findsOneWidget);
    expect(find.bySemanticsLabel('Throw'), findsOneWidget);
  });

  testWidgets('holding the touch move button moves the real player',
      (tester) async {
    final game = ChaosKitchenGame(
      level: Levels.world1.first,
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
    final rightButton = find.bySemanticsLabel('Move right');
    final gesture = await tester.startGesture(tester.getCenter(rightButton));
    game.update(0.1);

    expect(player.position.x, greaterThan(startX));
    await gesture.up();
  });
}
