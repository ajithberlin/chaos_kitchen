import 'dart:async';

import 'package:chaos_kitchen/game/systems/audio_manager.dart';

/// Global test setup.
///
/// Silences the audio singleton before any test runs so `flame_audio` never
/// touches platform channels (which are unavailable in the test harness and
/// would surface as async `MissingPluginException`s).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AudioManager.instance.muted = true;
  await testMain();
}
