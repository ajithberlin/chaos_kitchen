import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/systems/audio_manager.dart';

class _FakeBgmController implements BgmController {
  final Completer<void> playStarted = Completer<void>();
  final Completer<void> allowPlay = Completer<void>();
  var playCalls = 0;
  var stopCalls = 0;
  var isPlaying = false;

  @override
  Future<void> play(String file, {required double volume}) async {
    playCalls++;
    playStarted.complete();
    await allowPlay.future;
    isPlaying = true;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    isPlaying = false;
  }
}

void main() {
  test('stopping BGM cancels a pending track start', () async {
    final controller = _FakeBgmController();
    final audio = AudioManager.forTesting(controller);

    final playFuture = audio.playBgm(AudioManager.bgmLevel);
    await controller.playStarted.future;

    await audio.stopBgm();
    controller.allowPlay.complete();
    await playFuture;

    expect(controller.playCalls, 1);
    expect(controller.stopCalls, greaterThanOrEqualTo(2));
    expect(controller.isPlaying, isFalse);
  });

  test('removing a game stops its BGM', () {
    final controller = _FakeBgmController();
    final audio = AudioManager.forTesting(controller);
    final game = ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: 1,
      audioManager: audio,
      onFinished: (_) {},
    );

    game.onRemove();

    expect(controller.stopCalls, 1);
  });
}
