import 'package:flutter/foundation.dart';
import 'package:flame_audio/flame_audio.dart';

/// The small BGM surface used by [AudioManager].
///
/// Keeping the player behind this interface makes the async lifecycle
/// behavior testable without depending on a platform audio channel.
abstract interface class BgmController {
  Future<void> play(String file, {required double volume});

  Future<void> stop();
}

class _FlameBgmController implements BgmController {
  @override
  Future<void> play(String file, {required double volume}) {
    return FlameAudio.bgm.play(file, volume: volume);
  }

  @override
  Future<void> stop() {
    return FlameAudio.bgm.stop();
  }
}

/// Central audio singleton: preloads SFX, plays one-shots, controls BGM.
/// Used from both the Flame world and Flutter UI (title screen, game screen),
/// which is why it is a singleton rather than a game-owned system.
class AudioManager {
  AudioManager._({BgmController? bgmController})
      : _bgmController = bgmController ?? _FlameBgmController();

  static final AudioManager instance = AudioManager._();

  @visibleForTesting
  factory AudioManager.forTesting(BgmController bgmController) =>
      AudioManager._(bgmController: bgmController);

  /// When true, playSfx/playBgm are no-ops. Tests and headless runs set this.
  bool muted = false;

  bool _initialized = false;
  final BgmController _bgmController;
  int _bgmRequest = 0;

  /// True once a BGM track actually started playing through the controller.
  /// Lets [stopBgm] skip the native player entirely when nothing is playing
  /// (e.g. in tests, where the audioplayers plugin does not exist).
  bool _bgmStarted = false;

  // SFX file names, relative to assets/audio/.
  static const String sfxPickup = 'pickup.mp3';
  static const String sfxPlace = 'place.mp3';
  static const String sfxChopDone = 'chop_done.mp3';
  static const String sfxCookDone = 'cook_done.mp3';
  static const String sfxCookBurnt = 'cook_burnt.mp3';
  static const String sfxWashDone = 'wash_done.mp3';
  static const String sfxServePerfect = 'serve_perfect.mp3';
  static const String sfxServeWrong = 'serve_wrong.mp3';
  static const String sfxTrash = 'trash.mp3';
  static const String sfxThrow = 'throw.mp3';
  static const String sfxExtinguish = 'extinguish.mp3';
  static const String sfxFireIgnite = 'fire_ignite.mp3';
  static const String sfxOrderSpawn = 'order_spawn.mp3';
  static const String sfxOrderExpire = 'order_expire.mp3';
  static const String sfxWin = 'win.mp3';

  static const String bgmMenu = 'bgm_menu.mp3';
  static const String bgmLevel = 'bgm_level.mp3';

  static const _sfxFiles = [
    sfxPickup,
    sfxPlace,
    sfxChopDone,
    sfxCookDone,
    sfxCookBurnt,
    sfxWashDone,
    sfxServePerfect,
    sfxServeWrong,
    sfxTrash,
    sfxThrow,
    sfxExtinguish,
    sfxFireIgnite,
    sfxOrderSpawn,
    sfxOrderExpire,
    sfxWin,
  ];

  /// Preload all SFX. Safe to call once from main().
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    if (muted) return;
    try {
      await FlameAudio.audioCache.loadAll(_sfxFiles);
    } catch (_) {
      // Missing/blocked audio must never break the game.
    }
  }

  /// Play a one-shot SFX file (name relative to assets/audio/).
  void playSfx(String file, {double volume = 0.8}) {
    if (muted) return;
    try {
      // Never awaited: audio errors must not surface as unhandled async
      // errors (especially in tests, where platform channels are mocked).
      FlameAudio.play(file, volume: volume).ignore();
    } catch (_) {}
  }

  Future<void> playBgm(String file, {double volume = 0.5}) async {
    if (muted) return;

    final request = ++_bgmRequest;
    try {
      // Stop first so a menu track cannot overlap the level track while the
      // previous async audio operation is still being prepared.
      await _bgmController.stop();
      if (request != _bgmRequest) return;

      await _bgmController.play(file, volume: volume);
      _bgmStarted = true;
      // A screen may have been removed while play() was awaiting the native
      // player. Cancel that late start as well.
      if (request != _bgmRequest) {
        await _bgmController.stop();
        _bgmStarted = false;
      }
    } catch (_) {}
  }

  Future<void> stopBgm() async {
    // Invalidate any in-flight playBgm call before stopping the player. This
    // prevents a late completion from restarting music after leaving a game.
    _bgmRequest++;
    // Never started (or muted before any track played): nothing to stop, and
    // touching the controller would construct the plugin-backed player.
    if (muted && !_bgmStarted) return;
    try {
      await _bgmController.stop();
      _bgmStarted = false;
    } catch (_) {}
  }
}
