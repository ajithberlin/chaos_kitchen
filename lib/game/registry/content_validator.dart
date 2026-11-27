import '../level/level_def.dart';
import 'content_database.dart';
import 'tile_def.dart';

/// Cross-reference validation over a loaded [ContentDatabase].
///
/// Pure Dart and side-effect free so `tools/validate_content.dart` (CLI) and
/// `test/content_validation_test.dart` run the exact same checks the game
/// runs at load time.
class ContentValidator {
  /// Returns a list of human-readable problems; empty means the content set
  /// is consistent.
  static List<String> validate(ContentDatabase db) {
    final errors = <String>[];
    _validateBalance(db, errors);
    _validateTiles(db, errors);
    _validateItems(db, errors);
    _validateRecipes(db, errors);
    for (final level in db.levels.all) {
      _validateLevel(db, level, errors);
    }
    return errors;
  }

  static void _validateBalance(ContentDatabase db, List<String> errors) {
    if (db.balance.version.isEmpty) errors.add('balance version is empty');
    for (var n = 1; n <= 6; n++) {
      if (!db.balance.parties.containsKey(n)) {
        errors.add('missing party profile $n');
      }
    }
    for (final entry in db.balance.levels.entries) {
      final level = db.levels.maybe(entry.key);
      if (level == null) {
        errors.add('balance references unknown level ${entry.key}');
        continue;
      }
      final usedTiles = level.map
          .expand((row) => row.split(''))
          .map((ch) => level.legend[ch])
          .whereType<String>()
          .toSet();
      final obtainable = _obtainableItems(db, usedTiles);
      final behaviors =
          usedTiles.map((id) => db.tiles.maybe(id)?.stationBehavior);
      if (!behaviors.any((b) => b is DispenserBehavior && b.item == 'plate')) {
        errors.add('balanced level ${level.id} requires a plate rack');
      }
      if (!behaviors.any((b) =>
          b is ProcessorBehavior && b.produces['plate_dirty'] == 'plate')) {
        errors.add('balanced level ${level.id} requires a washer');
      }
      for (final difficulty in ['easy', 'normal', 'hard']) {
        final pool = entry.value.recipePools[difficulty];
        if (pool == null ||
            pool.isEmpty ||
            pool.toSet().length != pool.length) {
          errors.add('invalid $difficulty pool for ${entry.key}');
          continue;
        }
        for (final id in pool) {
          final recipe = db.recipes.maybe(id);
          if (recipe == null) {
            errors.add('balance references unknown recipe $id');
            continue;
          }
          if (recipe.required.isEmpty || recipe.required.length > 8) {
            errors.add('unsupported ingredient count for $id');
          }
          if (!recipe.required.every(obtainable.contains)) {
            errors.add('balance recipe $id cannot be prepared on ${entry.key}');
          }
          final estimate = entry.value.preparationEstimates[id];
          if (estimate == null || estimate >= level.duration - 3) {
            errors.add('invalid preparation estimate for ${entry.key}/$id');
          }
        }
      }
    }
    if (db.index.balanceFiles.isNotEmpty) {
      for (final level in db.levels.all) {
        if (!db.balance.levels.containsKey(level.id)) {
          errors.add('missing balance for ${level.id}');
        }
      }
    }
    for (final entry in db.campaign.entries) {
      if (!db.levels.contains(entry.key)) {
        errors.add('unknown campaign level ${entry.key}');
      }
      for (final prerequisite in entry.value) {
        if (!db.levels.contains(prerequisite)) {
          errors.add('unknown prerequisite $prerequisite');
        }
      }
    }
    final visiting = <String>{}, visited = <String>{};
    void visit(String id) {
      if (visiting.contains(id)) {
        errors.add('campaign prerequisite cycle at $id');
        return;
      }
      if (!visited.add(id)) return;
      visiting.add(id);
      for (final next in db.campaign[id] ?? <String>[]) {
        visit(next);
      }
      visiting.remove(id);
    }

    for (final id in db.campaign.keys) {
      visit(id);
    }
  }

  static void _validateTiles(ContentDatabase db, List<String> errors) {
    final effectIds = db.index.effects.map((e) => e.id).toSet();
    for (final tile in db.tiles.all) {
      _checkSprite(db, tile.sprite, 'tile ${tile.id}', errors);
      final behavior = tile.stationBehavior;
      switch (behavior) {
        case DispenserBehavior b:
          if (b.item != 'plate' && !db.items.contains(b.item)) {
            errors.add('tile ${tile.id}: dispenser item "${b.item}" unknown');
          }
        case ProcessorBehavior b:
          if (b.effect != null && !effectIds.contains(b.effect)) {
            errors.add(
                'tile ${tile.id}: processor effect "${b.effect}" not in content index');
          }
          b.produces.forEach((input, output) {
            if (input != 'plate_dirty' && !db.items.contains(input)) {
              errors.add('tile ${tile.id}: processor input "$input" unknown');
            }
            if (output != 'plate' && !db.items.contains(output)) {
              errors.add('tile ${tile.id}: processor output "$output" unknown');
            }
          });
        default:
          break;
      }
      final animation = tile.animation;
      if (animation != null) {
        for (final frame in animation.frames) {
          _checkSprite(db, frame, 'tile ${tile.id} animation', errors);
        }
      }
    }
  }

  static void _validateItems(ContentDatabase db, List<String> errors) {
    for (final item in db.items.all) {
      _checkSprite(db, item.sprite, 'item ${item.id}', errors);
      for (final stage in item.cookStages) {
        if (!db.items.contains(stage.becomes)) {
          errors.add(
              'item ${item.id}: cook stage target "${stage.becomes}" unknown');
        }
      }
    }
  }

  static void _validateRecipes(ContentDatabase db, List<String> errors) {
    for (final recipe in db.recipes.all) {
      for (final itemId in recipe.required) {
        if (!db.items.contains(itemId)) {
          errors.add('recipe ${recipe.id}: requires unknown item "$itemId"');
        }
      }
      _checkSprite(db, recipe.plateSprite, 'recipe ${recipe.id}', errors);
    }
  }

  static void _validateLevel(
      ContentDatabase db, LevelDef level, List<String> errors) {
    final id = 'level ${level.id}';

    // Map shape + legend coverage.
    if (level.map.isEmpty) {
      errors.add('$id: empty map');
      return;
    }
    final cols = level.map.first.length;
    final rows = level.map.length;
    final usedTileIds = <String>{};
    var spawnCount = 0;
    for (var y = 0; y < rows; y++) {
      final row = level.map[y];
      if (row.length != cols) {
        errors.add('$id: row $y has length ${row.length}, expected $cols');
      }
      for (var x = 0; x < row.length; x++) {
        final ch = row[x];
        final target = level.legend[ch];
        if (target == null) {
          errors.add('$id: char "$ch" at ($x,$y) has no legend entry');
          continue;
        }
        if (target == 'spawn') {
          spawnCount++;
          continue;
        }
        if (!db.tiles.contains(target)) {
          errors.add('$id: legend maps "$ch" to unknown tile "$target"');
          continue;
        }
        usedTileIds.add(target);
      }
    }
    if (spawnCount == 0) {
      errors.add('$id: no spawn tiles');
    }

    // Tileset must correspond to a tile sheet theme.
    final hasTheme = db.index.sheets
        .any((s) => s.role == 'tiles' && s.theme == level.tileset);
    if (!hasTheme) {
      errors.add('$id: no tile sheet with theme "${level.tileset}"');
    }

    // Order pool resolves and every recipe is cookable on this map.
    for (final recipeId in level.orderPool) {
      final recipe = db.recipes.maybe(recipeId);
      if (recipe == null) {
        errors.add('$id: orderPool references unknown recipe "$recipeId"');
        continue;
      }
      final obtainable = _obtainableItems(db, usedTileIds);
      for (final itemId in recipe.required) {
        if (!obtainable.contains(itemId)) {
          errors.add(
              '$id: recipe "$recipeId" requires "$itemId" which no station chain on this map can produce');
        }
      }
    }

    // Movers (parsed in Phase A, live in Phase B).
    for (final mover in level.movers) {
      if (mover.kind != 'mover' && mover.kind != 'door') {
        errors.add('$id: mover ${mover.id} has unknown kind "${mover.kind}"');
        continue;
      }
      if (mover.kind == 'door' && mover.rule['type'] == 'timer') {
        final period = mover.rule['period'];
        final open = mover.rule['openFor'];
        if (period is! num ||
            !period.isFinite ||
            open is! num ||
            !open.isFinite ||
            open <= 0 ||
            open >= period ||
            mover.tiles.isEmpty) {
          errors.add('$id: invalid timer for door ${mover.id}');
        }
      }
      final cart = mover.stationRef == 'rail_cart';
      if (cart) {
        final path = mover.path;
        if (path.length != 2 ||
            mover.speed <= 0 ||
            !mover.speed.isFinite ||
            (path[0][0] != path[1][0] && path[0][1] != path[1][1]) ||
            (path[0][0] == path[1][0] && path[0][1] == path[1][1])) {
          errors.add('$id: invalid serving cart track');
          continue;
        }
        final dx = (path[1][0] - path[0][0]).sign;
        final dy = (path[1][1] - path[0][1]).sign;
        var x = path[0][0], y = path[0][1];
        for (var step = 0; x >= 0 && x < cols && y >= 0 && y < rows; step++) {
          final tile = level.legend[level.map[y][x]];
          if (tile != (step == 0 ? 'rail_cart' : 'rail_track')) {
            errors.add('$id: missing cart track at ($x,$y)');
            break;
          }
          if (x == path[1][0] && y == path[1][1]) break;
          x += dx;
          y += dy;
        }
      }
      final points = mover.kind == 'door' ? mover.tiles : mover.path;
      for (final p in points) {
        if (p[0] < 0 || p[1] < 0 || p[0] >= cols || p[1] >= rows) {
          errors.add(
              '$id: ${mover.kind} ${mover.id} point (${p[0]},${p[1]}) out of bounds');
          continue;
        }
        if (mover.kind == 'mover' &&
            !cart &&
            !_walkableAt(db, level, p[0], p[1])) {
          errors.add(
              '$id: mover ${mover.id} path (${p[0]},${p[1]}) is not walkable');
        }
      }
    }
  }

  static bool _walkableAt(ContentDatabase db, LevelDef level, int x, int y) {
    final ch = level.map[y][x];
    final target = level.legend[ch];
    if (target == 'spawn') return true;
    return target != null && (db.tiles.maybe(target)?.walkable ?? false);
  }

  /// Fixpoint closure of what a level's stations can produce: dispenser items
  /// plus everything reachable through processor / cook chains.
  static Set<String> _obtainableItems(ContentDatabase db, Set<String> tileIds) {
    final obtainable = <String>{};
    var hasCooker = false;
    for (final tileId in tileIds) {
      final behavior = db.tiles.maybe(tileId)?.stationBehavior;
      if (behavior is DispenserBehavior) {
        obtainable.add(behavior.item);
      } else if (behavior is CookerBehavior) {
        hasCooker = true;
      }
    }
    var changed = true;
    while (changed) {
      changed = false;
      for (final tileId in tileIds) {
        final behavior = db.tiles.maybe(tileId)?.stationBehavior;
        if (behavior is ProcessorBehavior) {
          behavior.produces.forEach((input, output) {
            final inputReady = input == 'plate_dirty'
                ? obtainable.contains('plate')
                : obtainable.contains(input);
            if (inputReady && obtainable.add(output)) changed = true;
          });
        }
      }
      if (hasCooker) {
        for (final item in db.items.all) {
          if (!obtainable.contains(item.id)) continue;
          for (final stage in item.cookStages) {
            if (obtainable.add(stage.becomes)) changed = true;
          }
        }
      }
    }
    return obtainable;
  }

  static void _checkSprite(
      ContentDatabase db, String sprite, String owner, List<String> errors) {
    // Sidecars may be absent (rendering then falls back to flat colors); only
    // enforce sprite presence when at least one sidecar was read.
    if (db.sheetSprites.values.every((names) => names.isEmpty)) return;
    if (!db.allSprites.contains(sprite)) {
      errors.add('$owner: sprite "$sprite" not found in any sheet sidecar');
    }
  }
}
