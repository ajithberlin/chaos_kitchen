import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../chaos_kitchen_game.dart';

abstract interface class ProgressionStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class PreferencesProgressionStorage implements ProgressionStorage {
  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> write(String key, String value) async {
    if (!await (await SharedPreferences.getInstance()).setString(key, value)) {
      throw StateError('Could not save chef progress');
    }
  }
}

/// One versioned snapshot commits records, settings and reward receipts together.
/// Writes are serialized; a failed write never publishes partially applied rewards.
class ProgressionService extends ChangeNotifier {
  ProgressionService(
      {ProgressionStorage? storage, Map<String, List<String>>? prerequisites})
      : _storage = storage ?? PreferencesProgressionStorage(),
        _prerequisites = prerequisites;
  static final instance = ProgressionService();
  static const saveKey = 'chaos_kitchen.progress.v1';
  static const backupKey = '$saveKey.backup';
  final ProgressionStorage _storage;
  Map<String, List<String>>? _prerequisites;
  Map<String, dynamic> _state = _empty();
  Future<void>? _initializing;
  Future<void> _pending = Future.value();
  String? _lastGood;
  static Map<String, dynamic> _empty() => {
        'schema': 1,
        'experience': 25,
        'coins': 0,
        'shifts': 0,
        'highScore': 0,
        'records': <String, dynamic>{},
        'cleared': <String>[],
        'receipts': <String>[],
        'settings': <String, dynamic>{},
      };
  int get experience => _state['experience'] as int;
  int get coins => _state['coins'] as int;
  int get shiftsCompleted => _state['shifts'] as int;
  int get highScore => _state['highScore'] as int;
  Map<String, dynamic> get settings =>
      Map.unmodifiable(_state['settings'] as Map<String, dynamic>);
  Map<String, dynamic> get records =>
      jsonDecode(jsonEncode(_state['records'])) as Map<String, dynamic>;
  int get rank {
    var rank = 1;
    var remaining = experience;
    while (remaining >= 100 + 25 * (rank - 1)) {
      remaining -= 100 + 25 * (rank - 1);
      rank++;
    }
    return rank;
  }

  int get rankProgress =>
      experience - (100 * (rank - 1) + 25 * (rank - 1) * (rank - 2) ~/ 2);
  int get rankRequirement => 100 + 25 * (rank - 1);

  Future<void> initialize() => _initializing ??= _load();
  Future<void> _load() async {
    _prerequisites ??= ((jsonDecode(await rootBundle
                .loadString('assets/content/progression/campaign.json'))
            as Map)['prerequisites'] as Map)
        .map((key, value) =>
            MapEntry(key as String, (value as List).cast<String>()));
    for (final key in [saveKey, backupKey]) {
      final raw = await _storage.read(key);
      if (raw == null) continue;
      try {
        final state = jsonDecode(raw) as Map<String, dynamic>;
        _validate(state);
        _state = state;
        _lastGood = raw;
        break;
      } catch (_) {/* Try the last-known-good snapshot. */}
    }
    notifyListeners();
  }

  static void _validate(Map<String, dynamic> state) {
    if (state['schema'] != 1) throw const FormatException('Unsupported save');
    for (final key in ['experience', 'coins', 'shifts', 'highScore']) {
      if (state[key] is! int || (state[key] as int) < 0) {
        throw FormatException('Invalid $key');
      }
    }
    for (final key in ['cleared', 'receipts']) {
      if (state[key] is! List || (state[key] as List).any((v) => v is! String)) {
        throw FormatException('Invalid $key');
      }
    }
    if (state['settings'] is! Map<String, dynamic> ||
        state['records'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid save');
    }
    for (final record in (state['records'] as Map).values) {
      if (record is! Map ||
          record['levelId'] is! String ||
          record['stars'] is! int ||
          record['stars'] < 0 ||
          record['stars'] > 3 ||
          record['score'] is! int ||
          record['completed'] is! int ||
          record['completed'] < 0) {
        throw const FormatException('Invalid record');
      }
    }
  }

  bool isUnlocked(String levelId) {
    final required = _prerequisites?[levelId];
    return required != null &&
        required.every((_state['cleared'] as List).contains);
  }

  int bestStars(String levelId) => (_state['records'] as Map)
      .values
      .where((r) => r['levelId'] == levelId)
      .fold<int>(0, (best, r) => math.max(best, r['stars'] as int));

  Future<void> _change(void Function(Map<String, dynamic>) mutate) {
    final operation = _pending.then((_) async {
      await initialize();
      final next = jsonDecode(jsonEncode(_state)) as Map<String, dynamic>;
      mutate(next);
      final encoded = jsonEncode(next);
      if (encoded == jsonEncode(_state)) return;
      if (_lastGood != null) await _storage.write(backupKey, _lastGood!);
      await _storage.write(saveKey, encoded);
      _lastGood = encoded;
      _state = next;
      notifyListeners();
    });
    _pending = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> addCoins(int amount) => amount <= 0
      ? Future.value()
      : _change((s) => s['coins'] = (s['coins'] as int) + amount);
  Future<void> addExperience(int amount) => amount <= 0
      ? Future.value()
      : _change((s) => s['experience'] = (s['experience'] as int) + amount);

  Future<void> saveSettings(Map<String, dynamic> values) =>
      _change((s) => s['settings'] = Map<String, dynamic>.from(values));
  Future<void> reset() => _change((s) {
        s.clear();
        s.addAll(_empty()..['experience'] = 0);
      });
  Future<void> record(GameResult result) {
    if (result.practice || result.runId == null || result.runId!.isEmpty) {
      return Future.value();
    }
    return _change((s) {
      final receipts = s['receipts'] as List;
      if (receipts.contains(result.runId)) return;
      if (result.stars < 0 || result.stars > 3 || result.completedDishes < 0) {
        throw ArgumentError('Invalid result');
      }
      final config = result.config;
      final stars = config?.starsFor(result.completedDishes) ?? result.stars;
      final key = jsonEncode([
        config?.balanceVersion ?? 'legacy',
        result.level.id,
        config?.difficulty.name ?? 'legacy',
        result.mode,
        config?.playerCount ?? 1
      ]);
      final records = s['records'] as Map;
      final previous = records[key] as Map?;
      records[key] = {
        'levelId': result.level.id,
        'legacy': config == null,
        'stars': math.max(stars, previous?['stars'] as int? ?? 0),
        'score': math.max(result.score, previous?['score'] as int? ?? 0),
        'completed': math.max(
            result.completedDishes, previous?['completed'] as int? ?? 0),
      };
      final cleared = s['cleared'] as List;
      final firstClear = stars > 0 && !cleared.contains(result.level.id);
      if (firstClear) cleared.add(result.level.id);
      final dishXp = config == null
          ? 0
          : math.min(
              20, 20 * result.completedDishes ~/ config.dishTargets.last);
      s['experience'] = (s['experience'] as int) +
          10 * stars +
          dishXp +
          (firstClear ? 40 : 0);
      s['coins'] = (s['coins'] as int) + 5 * stars;
      s['shifts'] = (s['shifts'] as int) + 1;
      s['highScore'] = math.max(s['highScore'] as int, result.score);
      receipts.add(result.runId);
    });
  }
}
