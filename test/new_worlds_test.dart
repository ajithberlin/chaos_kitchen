import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/level/level_loader.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/ui/level_select.dart';

void main() {
  const themes = [
    'pancake',
    'singapore',
    'chinese',
    'hotpot',
    'burger',
    'hawker'
  ];

  for (final theme in themes) {
    testWidgets('$theme map animation changes pixels and loops',
        (tester) async {
      final level = ContentDatabase.instance!.levels.all
          .singleWhere((l) => l.tileset == theme);
      final game =
          ChaosKitchenGame(level: level, playerCount: 2, onFinished: (_) {});
      await tester.runAsync(() async {
        await tester.pumpWidget(GameWidget<ChaosKitchenGame>(game: game));
        await tester.pump();
        await game.toBeLoaded();
        await game.ready();
        final renderer =
            game.world.children.whereType<KitchenRenderer>().single;
        Future<List<int>> pixels(double time) async {
          game.elapsed = time;
          final recorder = ui.PictureRecorder();
          renderer.render(ui.Canvas(recorder));
          final picture = recorder.endRecording();
          final image = await picture.toImage(900, 700);
          final bytes = await image.toByteData();
          image.dispose();
          picture.dispose();
          return bytes!.buffer.asUint8List().toList();
        }

        final first = await pixels(0);
        expect(await pixels(0.25), isNot(equals(first)));
        expect(await pixels(1), equals(first));
      });
      expect(game.players, hasLength(2));
      expect(tester.takeException(), isNull);
    });
  }

  test('six food worlds have cookable recipes and reachable stations', () {
    final db = ContentDatabase.instance!;
    for (final theme in themes) {
      final levels = db.levels.all.where((l) => l.tileset == theme).toList();
      expect(levels, hasLength(1), reason: theme);
      final level = levels.single;
      expect(level.orderPool, hasLength(3));
      final loaded = LevelLoader.load(level);
      final grid = loaded.grid;
      final visited = <String>{};
      final queue = [loaded.p1Spawn];
      while (queue.isNotEmpty) {
        final p = queue.removeLast();
        final x = p[0], y = p[1];
        if (x < 0 || y < 0 || x >= grid.cols || y >= grid.rows) continue;
        if (!db.tiles.byId(grid.at(x, y)).walkable) continue;
        if (!visited.add('$x,$y')) continue;
        queue.addAll([
          [x - 1, y],
          [x + 1, y],
          [x, y - 1],
          [x, y + 1]
        ]);
      }
      expect(visited, contains(loaded.p2Spawn.join(',')));
      for (final s in loaded.stations) {
        expect(
            [
              '${s.gx - 1},${s.gy}',
              '${s.gx + 1},${s.gy}',
              '${s.gx},${s.gy - 1}',
              '${s.gx},${s.gy + 1}',
            ].any(visited.contains),
            isTrue,
            reason: '$theme station ${s.gx},${s.gy}');
      }
      expect(grid.tiles.where((id) => db.tiles.byId(id).animation != null),
          isNotEmpty);
    }
  });

  test('playing a new destination preserves World 1 progression', () {
    final db = ContentDatabase.instance!;
    Progress.unlocked = 1;
    final level = db.levels.byId('2-1');
    Progress.record(level, 2, db.levels.all);
    expect(Progress.stars[level.id], 2);
    expect(Progress.unlocked, 1);
    Progress.stars.remove(level.id);
  });

  testWidgets('world selector fits a narrow phone screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester
        .pumpWidget(const MaterialApp(home: LevelSelectScreen(playerCount: 2)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('world-selector')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new worlds can be selected without completing world one',
      (tester) async {
    Progress.unlocked = 1;
    await tester
        .pumpWidget(const MaterialApp(home: LevelSelectScreen(playerCount: 1)));
    expect(find.byKey(const ValueKey('world-selector')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('world-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pancake Shop').last);
    await tester.pumpAndSettle();
    expect(find.text('Maple Morning'), findsOneWidget);
    expect(find.text('WORLD 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
