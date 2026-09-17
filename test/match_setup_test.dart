import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/systems/match_balance.dart';
import 'package:chaos_kitchen/ui/match_setup_dialog.dart';

void main() {
  testWidgets(
      'setup previews difficulty targets and finite plates before starting',
      (tester) async {
    GameDifficulty? selected;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      selected = await showMatchSetup(context,
                          ContentDatabase.instance!.levels.byId('1-1'), 1);
                    },
                    child: const Text('SETUP'))))));
    await tester.tap(find.text('SETUP'));
    await tester.pumpAndSettle();
    expect(find.text('Serve 4 dishes to clear'), findsOneWidget);
    expect(find.text('3 shared plates · Wash to reuse'), findsOneWidget);
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();
    expect(find.text('Serve 5 dishes to clear'), findsOneWidget);
    expect(find.text('2 shared plates · Wash to reuse'), findsOneWidget);
    await tester.tap(find.text('START SHIFT'));
    await tester.pumpAndSettle();
    expect(selected, GameDifficulty.hard);
  });
}
