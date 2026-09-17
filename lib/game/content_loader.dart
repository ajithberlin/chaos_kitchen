import 'package:flutter/services.dart' show rootBundle;

import 'registry/content_database.dart';

/// Flutter entry point for content loading: reads `assets/content/` through
/// the asset bundle and stores the validated result in
/// [ContentDatabase.instance]. Idempotent — later calls return the cached
/// database unless [forceReload] is set.
Future<ContentDatabase> loadGameContent({bool forceReload = false}) {
  final cached = ContentDatabase.instance;
  if (!forceReload && cached != null) return Future.value(cached);
  return ContentDatabase.loadFrom(_readAsset);
}

Future<String?> _readAsset(String path) async {
  try {
    return await rootBundle.loadString(path);
  } catch (_) {
    return null;
  }
}
