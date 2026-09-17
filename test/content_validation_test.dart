import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/content_loader.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/registry/content_validator.dart';
import 'package:chaos_kitchen/game/registry/tile_def.dart';

/// Guards the bundled `assets/content/` set: it must load through the same
/// path the game uses and pass the full cross-reference validator.
void main() {
  test('bundled content loads and validates cleanly', () async {
    final db = await loadGameContent();

    expect(ContentValidator.validate(db), isEmpty);
    expect(db.contentHash, hasLength(8));

    expect(
      db.levels.ids,
      containsAll(['1-1', '1-2', '1-3', '1-4', '1-5', '1-6', '1-Boss']),
    );

    // Spot-check the content mirrors the original hardcoded game data.
    final patty = db.items.byId('patty_raw');
    expect(patty.cookStages, hasLength(3));
    expect(patty.cookStages.last.becomes, 'patty_burnt');

    final salad = db.recipes.byId('salad');
    expect(salad.baseScore, 40);
    expect(salad.required, ['tomato_chopped']);

    final sink = db.tiles.byId('sink');
    final sinkBehavior = sink.stationBehavior;
    expect(sinkBehavior, isA<ProcessorBehavior>());
    expect(
      (sinkBehavior as ProcessorBehavior).produces['plate_dirty'],
      'plate',
    );

    final cafe = db.levels.byId('1-6');
    expect(cafe.tileset, 'cafe');
    expect(cafe.map, hasLength(16));

    final boss = db.levels.byId('1-Boss');
    expect(boss.isBoss, isTrue);
    expect(boss.fireEnabled, isTrue);
  });

  test('the validator flags dangling references', () async {
    Future<String?> read(String path) => switch (path) {
          'assets/content/content_index.json' => Future.value('''
{
  "version": 1,
  "sheets": [],
  "characters": [],
  "effects": [],
  "tileFiles": ["tiles.json"],
  "itemFiles": ["items.json"],
  "recipeFiles": ["recipes.json"],
  "levelFiles": ["levels.json"]
}
'''),
          'tiles.json' => Future.value('''
{"tiles": [
  {"id": "floor_a", "sprite": "floor_a", "walkable": true}
]}
'''),
          'items.json' => Future.value('''
{"items": [
  {"id": "tomato_raw", "sprite": "tomato_raw"}
]}
'''),
          'recipes.json' => Future.value('''
{"recipes": [
  {"id": "salad", "label": "Salad", "requires": ["ghost_item"]}
]}
'''),
          'levels.json' => Future.value('''
{"id": "t-1", "name": "Test",
 "legend": {".": "floor_a", "1": "spawn"},
 "map": ["..."],
 "orderPool": ["salad", "ghost_recipe"],
 "duration": 60, "starThresholds": [10, 20, 30],
 "orderInterval": {"start": 10, "end": 5}}
'''),
          _ => Future.value(null),
        };

    Object? error;
    try {
      await ContentDatabase.loadFrom(read);
    } on ContentException catch (e) {
      error = e;
    }
    expect(error, isA<ContentException>());
    final errors = (error! as ContentException).errors;
    expect(errors, isNotEmpty);
    expect(errors.any((e) => e.contains('ghost_item')), isTrue,
        reason: 'recipe requires an unknown item: $errors');
    expect(errors.any((e) => e.contains('ghost_recipe')), isTrue,
        reason: 'level order pool references an unknown recipe: $errors');
    expect(errors.any((e) => e.contains('spawn')), isTrue,
        reason: 'map has no spawn tile: $errors');
  });
}
