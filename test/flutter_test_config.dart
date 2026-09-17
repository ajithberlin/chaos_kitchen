import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chaos_kitchen/game/systems/progression_service.dart';

import 'package:chaos_kitchen/game/assets_manifest.dart';
import 'package:chaos_kitchen/game/content_loader.dart';
import 'package:chaos_kitchen/game/systems/audio_manager.dart';
import 'package:flutter_test/flutter_test.dart';

/// Global test setup.
///
/// Silences the audio singleton before any test runs so `flame_audio` never
/// touches platform channels (which are unavailable in the test harness and
/// would surface as async `MissingPluginException`s), and loads the bundled
/// content database plus the asset manifest so every test sees the same
/// registry-driven game data as the running app (and the loading screen's
/// preload resolves from cache under fake async).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  await ProgressionService.instance.initialize();
  AudioManager.instance.muted = true;
  final db = await loadGameContent();
  await AssetManifest.load(db);
  await testMain();
}
