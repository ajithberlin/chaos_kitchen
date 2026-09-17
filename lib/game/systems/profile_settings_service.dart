import 'package:flutter/foundation.dart';

import 'audio_manager.dart';

/// Represents a selectable chef character avatar.
enum ChefAvatar {
  cat(id: 'cat', displayName: 'Chef Whiskers', assetPath: 'assets/images/characters/cat.png'),
  dog(id: 'dog', displayName: 'Chef Barkly', assetPath: 'assets/images/characters/dog.png'),
  raccoon(id: 'raccoon', displayName: 'Chef Bandit', assetPath: 'assets/images/characters/raccoon.png'),
  chicken(id: 'chicken', displayName: 'Chef Cluck', assetPath: 'assets/images/characters/chicken.png'),
  human(id: 'human', displayName: 'Chef Hero', assetPath: '');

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
  ProfileSettingsService._();

  static final ProfileSettingsService instance = ProfileSettingsService._();

  // --- Profile State ---
  String _chefName = 'Chef Cookie';
  ChefAvatar _avatar = ChefAvatar.cat;
  int _coins = 0;
  int _experience = 25;
  int _shiftsCompleted = 0;
  int _highScore = 0;

  String get chefName => _chefName;
  ChefAvatar get avatar => _avatar;
  int get coins => _coins;
  int get experience => _experience;
  int get shiftsCompleted => _shiftsCompleted;
  int get highScore => _highScore;

  /// Computed level based on total experience / stars.
  int get level => 1 + (_experience ~/ 100);

  /// XP within current level (0 to 99).
  int get levelProgressXp => _experience % 100;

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
    notifyListeners();
  }

  void setAvatar(ChefAvatar avatar) {
    if (_avatar == avatar) return;
    _avatar = avatar;
    notifyListeners();
  }

  void addCoins(int amount) {
    if (amount <= 0) return;
    _coins += amount;
    notifyListeners();
  }

  void addExperience(int amount) {
    if (amount <= 0) return;
    _experience += amount;
    notifyListeners();
  }

  void recordShiftCompleted({required int score, required int stars}) {
    _shiftsCompleted++;
    if (score > _highScore) _highScore = score;
    _experience += (stars * 40) + (score ~/ 10);
    _coins += (stars * 15) + (score ~/ 20);
    notifyListeners();
  }

  // --- Settings Mutations ---
  void setBgmVolume(double volume) {
    _bgmVolume = volume.clamp(0.0, 1.0);
    if (!_muted) {
      AudioManager.instance.playBgm(AudioManager.bgmMenu, volume: _bgmVolume);
    }
    notifyListeners();
  }

  void setSfxVolume(double volume) {
    _sfxVolume = volume.clamp(0.0, 1.0);
    notifyListeners();
  }

  void setMuted(bool isMuted) {
    _muted = isMuted;
    AudioManager.instance.muted = isMuted;
    if (isMuted) {
      AudioManager.instance.stopBgm();
    } else {
      AudioManager.instance.playBgm(AudioManager.bgmMenu, volume: _bgmVolume);
    }
    notifyListeners();
  }

  void toggleMute() => setMuted(!_muted);

  void setScreenShake(bool enabled) {
    _screenShake = enabled;
    notifyListeners();
  }

  void setTouchControls(String mode) {
    _touchControls = mode;
    notifyListeners();
  }

  /// Play a test SFX using current volume.
  void previewSfx() {
    if (_muted) return;
    AudioManager.instance.playSfx(AudioManager.sfxServePerfect, volume: _sfxVolume);
  }

  /// Reset all player data to initial defaults.
  void resetAllProgress() {
    _chefName = 'Chef Cookie';
    _avatar = ChefAvatar.cat;
    _coins = 0;
    _experience = 0;
    _shiftsCompleted = 0;
    _highScore = 0;
    _bgmVolume = 0.5;
    _sfxVolume = 0.8;
    _muted = false;
    _screenShake = true;
    _touchControls = 'auto';
    AudioManager.instance.muted = false;
    notifyListeners();
  }
}
