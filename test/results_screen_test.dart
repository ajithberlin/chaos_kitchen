import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/content_loader.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/ui/components/pixel_nine_slice_button.dart';
import 'package:chaos_kitchen/ui/generated/shift_buttons.g.dart';
import 'package:chaos_kitchen/ui/results_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testLevel = LevelDef(
    id: '1-1',
    name: 'Poppy Picnic',
    legend: {'#': 'counter', '.': 'floor', 'P': 'spawn'},
    map: [
      '####',
      '#P.#',
      '####',
    ],
    orderPool: ['burger'],
    duration: 150,
    starThresholds: [100, 220, 360],
    orderIntervalStart: 8,
    orderIntervalEnd: 4,
  );

  group('ResultsScreen UI', () {
    setUpAll(() async {
      // Load content database so levels list exists
      try {
        await loadGameContent();
      } catch (_) {
        // Fallback in case asset loader isn't fully mocked
      }
    });

    testWidgets(
        'renders success header, level name, score, thresholds, and 3 buttons',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final result = GameResult(
        level: testLevel,
        score: 364,
        stars: 3,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultsScreen(
            result: result,
            playerCount: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Non-scrollable: no Scrollable widget in tree
      expect(find.byType(Scrollable), findsNothing);

      // Top bar removed
      expect(find.text('kOZ Kitchen'), findsNothing);
      expect(find.text('WORLD 1'), findsNothing);

      // Level designation
      expect(find.text('1-1 Poppy Picnic'), findsOneWidget);

      // Score and star threshold guide
      expect(find.text('Score: '), findsOneWidget);
      expect(find.text('364'), findsOneWidget);
      expect(find.text('Stars at 100 / 220 / 360 pts'), findsOneWidget);

      // 9-slice buttons
      expect(find.text('RETRY'), findsOneWidget);
      expect(find.text('NEXT LEVEL'), findsOneWidget);
      expect(find.text('LEVEL SELECT'), findsOneWidget);
      expect(find.byType(PixelNineSliceButton), findsNWidgets(3));

      // Buttons aligned on ONE horizontal line
      final retryDy = tester.getTopLeft(find.text('RETRY')).dy;
      final nextDy = tester.getTopLeft(find.text('NEXT LEVEL')).dy;
      final selectDy = tester.getTopLeft(find.text('LEVEL SELECT')).dy;
      expect((retryDy - nextDy).abs(), lessThan(4.0));
      expect((retryDy - selectDy).abs(), lessThan(4.0));
    });

    testWidgets(
        'fits on mobile landscape viewport without scrolling or overflowing',
        (tester) async {
      tester.view.physicalSize = const Size(740, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final result = GameResult(
        level: testLevel,
        score: 364,
        stars: 3,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultsScreen(
            result: result,
            playerCount: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Scrollable), findsNothing);
      expect(find.text('1-1 Poppy Picnic'), findsOneWidget);
      expect(find.text('RETRY'), findsOneWidget);
      expect(find.text('NEXT LEVEL'), findsOneWidget);
      expect(find.text('LEVEL SELECT'), findsOneWidget);

      final retryDy = tester.getTopLeft(find.text('RETRY')).dy;
      final nextDy = tester.getTopLeft(find.text('NEXT LEVEL')).dy;
      final selectDy = tester.getTopLeft(find.text('LEVEL SELECT')).dy;
      expect((retryDy - nextDy).abs(), lessThan(4.0));
      expect((retryDy - selectDy).abs(), lessThan(4.0));
    });

    testWidgets(
        'renders SHIFT OVER on failed shift with 0 stars and hides NEXT LEVEL',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final result = GameResult(
        level: testLevel,
        score: 45,
        stars: 0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultsScreen(
            result: result,
            playerCount: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SHIFT OVER'), findsOneWidget);
      expect(find.text('RETRY'), findsOneWidget);
      expect(find.text('LEVEL SELECT'), findsOneWidget);
      expect(find.text('NEXT LEVEL'), findsNothing);
      expect(find.byType(PixelNineSliceButton), findsNWidgets(2));
    });

    testWidgets('tapping LEVEL SELECT pops the navigator', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      var popped = false;
      final result = GameResult(
        level: testLevel,
        score: 250,
        stars: 2,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Navigator(
            onDidRemovePage: (page) {
              popped = true;
            },
            pages: [
              const MaterialPage<void>(child: Text('Previous Page')),
              MaterialPage<void>(
                child: ResultsScreen(
                  result: result,
                  playerCount: 1,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('LEVEL SELECT'));
      await tester.pumpAndSettle();

      expect(popped, isTrue);
    });

    testWidgets(
        'PixelNineSliceButton renders 9-slice centerSlice and handles interaction',
        (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PixelNineSliceButton(
                label: 'CLICK ME',
                states: ShiftButtons.byComponentAndState['btn_primary']!,
                width: 150,
                height: 48,
                showFocusCorners: true,
                onPressed: () => pressed = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CLICK ME'), findsOneWidget);
      await tester.tap(find.text('CLICK ME'));
      await tester.pumpAndSettle();

      expect(pressed, isTrue);
    });
  });
}
