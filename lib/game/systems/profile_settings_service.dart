import 'package:flutter/foundation.dart';

import 'audio_manager.dart';
import 'match_balance.dart';
import 'progression_service.dart';

/// Represents a selectable chef character avatar.
enum ChefAvatar {
  cat(
      id: 'cat',
      displayName: 'Witch Whiskers',
      assetPath: 'assets/images/characters/oz_cat.png'),
  dog(
      id: 'dog',
      displayName: 'Scout Barkly',
      assetPath: 'assets/images/characters/oz_dog.png'),
  raccoon(
      id: 'raccoon',
      displayName: 'Tin Bandit',
      assetPath: 'assets/images/characters/oz_raccoon.png'),
  chicken(
      id: 'chicken',
      displayName: 'Queen Cluck',
      assetPath: 'assets/images/characters/oz_chicken.png'),
  human(
      id: 'human',
      displayName: 'Wizard Pip',
      assetPath: 'assets/images/characters/oz_human.png');

  const ChefAvatar({
    required this.id,
    required this.displayName,
    required this.assetPath,
  });

  final String id;
  final String displayName;
  final String assetPath;

  static ChefAvatar fromId(String id) {
    return ChefAvatar.values.firstWhere(
      (a) => a.id == id,
      orElse: () => ChefAvatar.cat,
    );
  }
}

/// Central state manager for the player's profile and game settings.
class ProfileSettingsService extends ChangeNotifier {
  ProfileSettingsService._() {
    final saved = ProgressionService.instance.settings;
    _chefName = saved['chefName'] is String &&
            (saved['chefName'] as String).trim().isNotEmpty
        ? saved['chefName'] as String
        : _chefName;
    _avatar = ChefAvatar.fromId(
        saved['avatar'] is String ? saved['avatar'] as String : 'cat');
    _bgmVolume = _volume(saved['bgmVolume'], 0.5);
    _sfxVolume = _volume(saved['sfxVolume'], 0.8);
    _muted = saved['muted'] is bool ? saved['muted'] as bool : false;
    _screenShake =
        saved['screenShake'] is bool ? saved['screenShake'] as bool : true;
    _touchControls = ['auto', 'always', 'off'].contains(saved['touchControls'])
        ? saved['touchControls'] as String
        : 'auto';
    _difficulty = GameDifficulty.values.firstWhere((d) => d.name == saved['difficulty'], orElse: () => GameDifficulty.normal);
    if (saved.containsKey('muted')) AudioManager.instance.muted = _muted;
    ProgressionService.instance.addListener(notifyListeners);
  }
  static double _volume(dynamic value, double fallback) =>
      value is num && value.isFinite && value >= 0 && value <= 1
          ? value.toDouble()
          : fallback;
  Future<void> _saveSettings() {
    final saved = ProgressionService.instance.saveSettings({
      'chefName': _chefName,
      'avatar': _avatar.id,
      'bgmVolume': _bgmVolume,
      'sfxVolume': _sfxVolume,
      'muted': _muted,
      'screenShake': _screenShake,
      'touchControls': _touchControls,
      'difficulty': _difficulty.name,
    }).catchError((Object error) {
      debugPrint('Could not save settings: $error');
    });
    notifyListeners();
    return saved;
  }

  static final ProfileSettingsService instance = ProfileSettingsService._();

  // --- Profile State ---
  String _chefName = 'Chef Cookie';
  ChefAvatar _avatar = ChefAvatar.cat;

  String get chefName => _chefName;
  ChefAvatar get avatar => _avatar;
  int get coins => ProgressionService.instance.coins;
  int get experience => ProgressionService.instance.experience;
  int get shiftsCompleted => ProgressionService.instance.shiftsCompleted;
  int get highScore => ProgressionService.instance.highScore;

  /// Cosmetic rank with an increasing XP requirement.
  int get level => ProgressionService.instance.rank;

  /// XP earned toward the current rank requirement.
  int get levelProgressXp => ProgressionService.instance.rankProgress;
  int get levelRequiredXp => ProgressionService.instance.rankRequirement;

  /// Title based on level.
  String get chefTitle {
    final lvl = level;
    if (lvl >= 10) return 'Executive Head Chef';
    if (lvl >= 7) return 'Master Chef';
    if (lvl >= 5) return 'Sous Chef';
    if (lvl >= 3) return 'Line Cook';
    if (lvl >= 2) return 'Prep Cook';
    return 'Apprentice Cook';
  }

  // --- Settings State ---
  GameDifficulty _difficulty = GameDifficulty.normal;
  GameDifficulty get difficulty => _difficulty;
  Future<void> setDifficulty(GameDifficulty value) {
    _difficulty = value;
    return _saveSettings();
  }

  double _bgmVolume = 0.5;
  double _sfxVolume = 0.8;
  bool _muted = false;
  bool _screenShake = true;
  String _touchControls = 'auto'; // 'auto', 'always', 'off'

  double get bgmVolume => _bgmVolume;
  double get sfxVolume => _sfxVolume;
  bool get muted => _muted;
  bool get screenShake => _screenShake;
  String get touchControls => _touchControls;

  // --- Profile Mutations ---
  void setChefName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == _chefName) return;
    _chefName = trimmed;
    _saveSettings();
  }

  void setAvatar(ChefAvatar avatar) {
    if (_avatar == avatar) return;
    _avatar = avatar;
    _saveSettings();
  }

  // --- Settings Mutations ---
  void setBgmVolume(double volume) {
    _bgmVolume = volume.clamp(0.0, 1.0);
    if (!_muted) {
      AudioManager.instance.playBgm(AudioManager.bgmMenu, volume: _bgmVolume);
    }
    _saveSettings();
  }

  void setSfxVolume(double volume) {
    _sfxVolume = volume.clamp(0.0, 1.0);
    _saveSettings();
  }

  void setMuted(bool isMuted) {
    _muted = isMuted;
    AudioManager.instance.muted = isMuted;
    if (isMuted) {
      AudioManager.instance.stopBgm();
    } else {
      AudioManager.instance.playBgm(AudioManager.bgmMenu, volume: _bgmVolume);
    }
    _saveSettings();
  }

  void toggleMute() => setMuted(!_muted);

  void setScreenShake(bool enabled) {
    _screenShake = enabled;
    _saveSettings();
  }

  void setTouchControls(String mode) {
    _touchControls = mode;
    _saveSettings();
  }

  /// Play a test SFX using current volume.
  void previewSfx() {
    if (_muted) return;
    AudioManager.instance
        .playSfx(AudioManager.sfxServePerfect, volume: _sfxVolume);
  }

  Future<void> addCoins(int amount) =>
      ProgressionService.instance.addCoins(amount);
  Future<void> addExperience(int amount) =>
      ProgressionService.instance.addExperience(amount);

  /// Reset all player data to initial defaults.
  Future<void> resetAllProgress() async {
    await ProgressionService.instance.reset();
    _chefName = 'Chef Cookie';
    _avatar = ChefAvatar.cat;
    _bgmVolume = 0.5;
    _sfxVolume = 0.8;
    _muted = false;
    _screenShake = true;
    _touchControls = 'auto';
    _difficulty = GameDifficulty.normal;
    AudioManager.instance.muted = false;
    _saveSettings();
  }
}
