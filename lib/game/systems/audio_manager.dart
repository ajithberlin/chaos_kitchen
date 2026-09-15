import 'package:flame_audio/flame_audio.dart';

/// Central audio singleton: preloads SFX, plays one-shots, controls BGM.
/// Used from both the Flame world and Flutter UI (title screen, game screen),
/// which is why it is a singleton rather than a game-owned system.
class AudioManager {
  AudioManager._();

  static final AudioManager instance = AudioManager._();

  /// When true, playSfx/playBgm are no-ops. Tests and headless runs set this.
  bool muted = false;

  bool _initialized = false;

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
    try {
      await FlameAudio.bgm.play(file, volume: volume);
    } catch (_) {}
  }

  Future<void> stopBgm() async {
    try {
      await FlameAudio.bgm.stop();
    } catch (_) {}
  }
}
