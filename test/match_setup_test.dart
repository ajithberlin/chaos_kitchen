import 'package:flutter/material.dart';
import 'package:flame/game.dart';
import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/systems/match_balance.dart';
import 'package:chaos_kitchen/game/systems/profile_settings_service.dart';
import 'package:chaos_kitchen/game/systems/progression_service.dart';
import 'package:chaos_kitchen/ui/dialogs/settings_dialog.dart';
import 'package:chaos_kitchen/ui/level_select.dart';
import 'package:chaos_kitchen/ui/game_screen.dart';

void main() {
  test('global difficulty survives reloading saved preferences', () async {
    final settings = ProfileSettingsService.instance;
    await settings.setDifficulty(GameDifficulty.hard);
    final restored = ProgressionService();
    await restored.initialize();
    expect(restored.settings['difficulty'], 'hard');
    await settings.setDifficulty(GameDifficulty.normal);
  });
  testWidgets('difficulty is saved in Settings', (tester) async {
    final settings = ProfileSettingsService.instance;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SettingsDialog())));
    await tester.ensureVisible(find.byKey(const ValueKey('difficulty-setting')));
    await tester.tap(find.byKey(const ValueKey('difficulty-setting')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hard').last);
    await tester.pumpAndSettle();
    expect(settings.difficulty, GameDifficulty.hard);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('tapping a level starts immediately using the global setting', (tester) async {
    await tester.runAsync(() => ProfileSettingsService.instance.setDifficulty(GameDifficulty.easy));
    await tester.pumpWidget(const MaterialApp(home: LevelSelectScreen(playerCount: 1)));
    await tester.tap(find.text('First Shift'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('START SHIFT'), findsNothing);
    final widget = tester.widget<GameWidget<ChaosKitchenGame>>(find.byType(GameWidget<ChaosKitchenGame>));
    expect(widget.game!.difficulty, GameDifficulty.easy);
    await tester.runAsync(() async { await tester.pump(); await Future<void>.delayed(const Duration(milliseconds: 100)); });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => ProfileSettingsService.instance.setDifficulty(GameDifficulty.normal));
  });
}
