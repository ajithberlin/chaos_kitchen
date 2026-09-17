import 'dart:convert';

import '../level/level_def.dart';
import 'content_database.dart' show ContentException;

/// Parses `assets/content/levels/*.json` documents into [LevelDef]s.
class LevelsJson {
  /// One level file -> one level definition.
  static LevelDef parse(String text, {String path = '<memory>'}) {
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw ContentException('invalid JSON object in $path');
    }
    return LevelDef.fromJson(decoded.cast<String, dynamic>());
  }

  /// Convenience for bundles that ship several levels in one JSON list.
  static List<LevelDef> parseList(String text, {String path = '<memory>'}) {
    final decoded = jsonDecode(text);
    if (decoded is! List) {
      throw ContentException('invalid JSON array in $path');
    }
    return decoded
        .whereType<Map>()
        .map((m) => LevelDef.fromJson(m.cast<String, dynamic>()))
        .toList(growable: false);
  }
}
