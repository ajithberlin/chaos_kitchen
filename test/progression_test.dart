import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/systems/match_balance.dart';
import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/game/systems/progression_service.dart';

class MemoryStorage implements ProgressionStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

const level = LevelDef(
    id: '1-1',
    name: 'First',
    legend: {},
    map: [],
    orderPool: [],
    duration: 150,
    starThresholds: [100, 200, 300],
    orderIntervalStart: 8,
    orderIntervalEnd: 4);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('failed runs do not unlock; first clear and receipts survive restart',
      () async {
    final storage = MemoryStorage();
    var service = ProgressionService(storage: storage, prerequisites: {
      '1-1': [],
      '1-2': ['1-1'],
      '2-1': []
    });
    await service.initialize();
    await service
        .record(GameResult(level: level, score: 20, stars: 0, runId: 'failed'));
    expect(service.isUnlocked('1-2'), false);
    expect(service.isUnlocked('2-1'), true);
    final result =
        GameResult(level: level, score: 120, stars: 1, runId: 'clear');
    await service.record(result);
    expect(service.experience, 75); // Preserve the existing 25 XP.
    expect(service.coins, 5);
    service = ProgressionService(storage: storage, prerequisites: {
      '1-1': [],
      '1-2': ['1-1']
    });
    await service.initialize();
    await service.record(result);
    expect(service.experience, 75);
    expect(service.isUnlocked('1-2'), true);
    expect(service.bestStars('1-1'), 1);
    await service.record(GameResult(
        level: level, score: 999, stars: 3, runId: 'practice', practice: true));
    expect(service.coins, 5);
  });
  test('dish counts award mode-specific stars and bounded rewards exactly once',
      () async {
    final service =
        ProgressionService(storage: MemoryStorage(), prerequisites: {
      '1-1': [],
      '1-2': ['1-1']
    });
    final actual = ContentDatabase.instance!.levels.byId('1-1');
    final config = MatchBalanceResolver.resolve(
        level: actual, playerCount: 2, difficulty: GameDifficulty.hard);
    await service.initialize();
    final result = GameResult(
        level: actual,
        score: 999999,
        stars: 3,
        completedDishes: config.dishTargets.first,
        config: config,
        runId: 'team',
        mode: 'lanCoop');
    await service.record(result);
    expect(service.bestStars('1-1'), 1,
        reason:
            'Dish count, not score or a stale stars field, determines stars');
    expect(service.coins, 5);
    expect(service.experience, lessThanOrEqualTo(95));
    final xp = service.experience;
    await service.record(result);
    expect(service.experience, xp);
    expect(service.records.keys.single, contains('lanCoop'));
    expect(service.records.keys.single, contains('hard'));
  });
  test('corrupt primary falls back to valid backup', () async {
    final storage = MemoryStorage();
    final service =
        ProgressionService(storage: storage, prerequisites: {'1-1': []});
    await service.initialize();
    await service
        .record(GameResult(level: level, score: 120, stars: 1, runId: 'one'));
    await service
        .record(GameResult(level: level, score: 200, stars: 2, runId: 'two'));
    storage.values[ProgressionService.saveKey] = '{broken';
    final restored =
        ProgressionService(storage: storage, prerequisites: {'1-1': []});
    await restored.initialize();
    expect(restored.bestStars('1-1'), 1);
    expect(restored.coins, 5);
  });
}
