// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/main.dart';
import 'package:chaos_kitchen/ui/hud.dart';
import 'package:chaos_kitchen/ui/level_select.dart';
import 'package:chaos_kitchen/ui/pixel_ui.dart';
import 'package:chaos_kitchen/ui/title_screen.dart';

void main() {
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
    expect(find.text('MULTIPLAYER'), findsNothing);
    expect(find.byType(Scrollable), findsNothing);
    expect(find.byType(PixelNineSlice), findsOneWidget);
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

    expect(find.text('SCORE'), findsOneWidget);
    expect(find.text('TIME LEFT'), findsOneWidget);
    expect(find.text('FIRST SHIFT'), findsOneWidget);
    expect(find.byType(PixelSticker), findsNothing);
  });

  testWidgets('starts the solo progression from the landing CTA',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: TitleScreen()));

    await tester.tap(find.text('START SHIFT'));
    await tester.pumpAndSettle();

    expect(find.text('SERVICE BOARD'), findsOneWidget);
    expect(find.text('First Shift'), findsOneWidget);
  });
}
