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
  testWidgets('a difficulty saved in Settings applies when launching a shift',
      (tester) async {
    final settings = ProfileSettingsService.instance;
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: SettingsDialog())));
    await tester
        .ensureVisible(find.byKey(const ValueKey('difficulty-setting')));
    await tester.tap(find.byKey(const ValueKey('difficulty-setting')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hard').last);
    await tester.pumpAndSettle();
    // Let the in-memory preferences plugin complete its writes before the
    // widget test's fake clock is disposed.
    for (var i = 0;
        i < 8 && ProgressionService.instance.settings['difficulty'] != 'hard';
        i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    expect(ProgressionService.instance.settings['difficulty'], 'hard');
    expect(settings.difficulty, GameDifficulty.hard);
    await tester
        .pumpWidget(const MaterialApp(home: LevelSelectScreen(playerCount: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Poppy Picnic'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('START SHIFT'), findsNothing);
    final widget = tester.widget<GameWidget<ChaosKitchenGame>>(
        find.byType(GameWidget<ChaosKitchenGame>));
    expect(widget.game!.difficulty, GameDifficulty.hard);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
