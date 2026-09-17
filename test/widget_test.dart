// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/main.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/ui/components/menu_action_card.dart';
import 'package:chaos_kitchen/ui/hud.dart';
import 'package:chaos_kitchen/ui/level_select.dart';
import 'package:chaos_kitchen/ui/multiplayer/multiplayer_menu.dart';
import 'package:chaos_kitchen/ui/pixel_ui.dart';
import 'package:chaos_kitchen/ui/title_screen.dart';

void main() {
  test('configures landscape-only device orientation', () {
    expect(
      kLandscapeOrientations,
      const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
    );
  });

  testWidgets('opens on a logo loading screen before the title screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ChaosKitchenApp());

    expect(find.byKey(const ValueKey('loading-logo')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.text('START SHIFT'), findsOneWidget);
  });

  testWidgets('shows the title screen', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: TitleScreen()));
    final semantics = tester.ensureSemantics();

    expect(find.text('CHAOS KITCHEN'), findsOneWidget);
    expect(find.text('SOLO CAMPAIGN'), findsOneWidget);
    expect(find.text('START SHIFT'), findsOneWidget);
    expect(find.text('2 PLAYERS'), findsNothing);
    expect(find.text('MULTIPLAYER'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    expect(find.byType(PrimaryHeroButton), findsNWidgets(2));
    expect(find.byType(PixelFrame), findsNothing);
    expect(find.bySemanticsLabel('Start solo shift'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('frames level select as the service board',
      (WidgetTester tester) async {
    Progress.stars.clear();
    Progress.unlocked = 1;

    await tester.pumpWidget(
      const MaterialApp(home: LevelSelectScreen(playerCount: 1)),
    );

    expect(find.text('WORLD 1'), findsOneWidget);
    expect(find.text('SERVICE BOARD'), findsOneWidget);
    expect(find.text('First Shift'), findsOneWidget);
    expect(find.text('BEST RUN'), findsOneWidget);
  });

  testWidgets('level select uses a horizontal shift rail without page scroll',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(956, 440));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Progress.stars.clear();
    Progress.unlocked = 1;

    await tester.pumpWidget(
      const MaterialApp(home: LevelSelectScreen(playerCount: 1)),
    );
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axis == Axis.horizontal,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axis == Axis.vertical,
      ),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('level-select-sticker')), findsOneWidget);
  });

  test('maps every World 1 shift to dedicated kitchen artwork', () {
    expect(
      ContentDatabase.instance!.levels.all
          .where((level) => level.worldId == '1')
          .map(levelArtAsset)
          .toList(),
      const [
        'assets/images/ui/generated/levels/world1_1_first_shift.png',
        'assets/images/ui/generated/levels/world1_2_lunch_rush.png',
        'assets/images/ui/generated/levels/world1_3_hot_kitchen.png',
        'assets/images/ui/generated/levels/world1_4_double_shift.png',
        'assets/images/ui/generated/levels/world1_5_dishes_kitchen.png',
        'assets/images/ui/generated/levels/world1_6_cafe_service.png',
        'assets/images/ui/generated/levels/world1_boss_dinner_inferno.png',
      ],
    );
  });

  testWidgets('shows the game hud as readable service telemetry',
      (WidgetTester tester) async {
    final state = ValueNotifier<HudState>(
      const HudState(
        score: 120,
        combo: 2,
        multiplier: 1.4,
        timeLeft: 82,
        duration: 150,
        orders: [],
        message: '',
        levelName: 'First Shift',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: KitchenHud(state: state))),
    );

    expect(find.text('SERVED'), findsOneWidget);
    expect(find.text('TIME LEFT'), findsOneWidget);
    expect(find.textContaining('Served 0 / 0'), findsOneWidget);
    expect(find.byType(PixelSticker), findsNothing);
  });

  testWidgets('keeps order ticket text inside the paper area',
      (WidgetTester tester) async {
    final state = ValueNotifier<HudState>(
      const HudState(
        score: 0,
        combo: 0,
        multiplier: 1,
        timeLeft: 120,
        duration: 150,
        orders: [
          OrderView(
            label: 'Burger',
            icons: ['plate_empty', 'bun'],
            fraction: 0.8,
          ),
        ],
        message: '',
        levelName: 'First Shift',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: KitchenHud(state: state)),
      ),
    );
    await tester.pump();

    final ticketLeft = tester.getTopLeft(find.byType(PixelSticker)).dx;
    final labelLeft = tester.getTopLeft(find.text('Burger')).dx;

    expect(labelLeft - ticketLeft, greaterThanOrEqualTo(32));
  });

  testWidgets('starts the solo progression from the landing CTA',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: TitleScreen()));

    await tester.tap(find.text('START SHIFT'));
    await tester.pumpAndSettle();

    expect(find.text('SERVICE BOARD'), findsOneWidget);
    expect(find.text('First Shift'), findsOneWidget);
  });

  testWidgets('opens the multiplayer menu from the landing CTA',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: TitleScreen()));

    await tester.tap(find.text('MULTIPLAYER'));
    await tester.pumpAndSettle();

    expect(find.byType(MultiplayerMenuScreen), findsOneWidget);
  });

  testWidgets('title screen has no render overflow at desktop viewport',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1434, 660));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: TitleScreen()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('level select has no render overflow at desktop viewport',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(956, 440));

    addTearDown(() => tester.binding.setSurfaceSize(null));
    Progress.stars.clear();
    Progress.unlocked = 1;

    await tester.pumpWidget(
      const MaterialApp(home: LevelSelectScreen(playerCount: 1)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the Dishes Kitchen card reachable on a short board',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(956, 440));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Progress.stars.clear();
    Progress.unlocked = 1;

    await tester.pumpWidget(
      const MaterialApp(home: LevelSelectScreen(playerCount: 1)),
    );
    await tester.pump();

    await tester.scrollUntilVisible(
      find.text('Dishes Kitchen'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Dishes Kitchen'), findsOneWidget);
  });
}
