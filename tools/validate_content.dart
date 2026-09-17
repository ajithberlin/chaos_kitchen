import 'dart:io';

import 'package:chaos_kitchen/game/registry/content_database.dart';

/// Pure-Dart content validator for CI and asset pipelines:
///
///   dart run tools/validate_content.dart
///
/// Reads `assets/content/` from the current working directory, builds the
/// [ContentDatabase] (which runs the full cross-reference validator) and
/// exits non-zero with every problem listed when validation fails.
Future<void> main() async {
  try {
    final db = await ContentDatabase.loadFrom(_readFile);
    stdout.writeln('Content OK: '
        '${db.tiles.all.length} tiles, '
        '${db.items.all.length} items, '
        '${db.recipes.all.length} recipes, '
        '${db.levels.all.length} levels '
        '(hash ${db.contentHash})');
  } on ContentException catch (e) {
    stderr.writeln(e.toString());
    exitCode = 1;
  }
}

Future<String?> _readFile(String path) async {
  final file = File(path);
  if (!file.existsSync()) return null;
  return file.readAsString();
}
