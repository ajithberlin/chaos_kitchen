import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/systems/match_balance.dart';

void main() {
  late ContentDatabase db;
  setUp(() async {
    db = await ContentDatabase.loadFrom((path) async {
      final file = File(path);
      return file.existsSync() ? file.readAsStringSync() : null;
    });
  });
  test('all authored combinations resolve immutable valid configs', () {
    expect(db.levels.all.length, 18);
    for (final level in db.levels.all) {
      for (final difficulty in GameDifficulty.values) {
        for (var players = 1; players <= 6; players++) {
          final config = MatchBalanceResolver.resolve(
              level: level,
              playerCount: players,
              difficulty: difficulty,
              seed: 7);
          expect(config.dishTargets,
              orderedEquals(config.dishTargets.toList()..sort()));
          expect(
              config.initialPlates,
              players +
                  2 +
                  (difficulty == GameDifficulty.easy
                      ? 1
                      : difficulty == GameDifficulty.hard
                          ? -1
                          : 0));
          expect(config.recipePool.every(db.recipes.contains), isTrue);
          expect(config.referencePrepSeconds, greaterThan(0));
          expect(config.starsFor(config.dishTargets.last), 3);
          expect(config.starsFor(0), 0);
          expect(ResolvedMatchConfig.fromJson(config.toJson()).toJson(),
              config.toJson());
          expect(() => config.dishTargets.add(99), throwsUnsupportedError);
        }
      }
    }
  });
  test('rounds only once and uses authored pools and ingredient capacity', () {
    final level = db.levels.byId('1-4');
    expect(
        MatchBalanceResolver.resolve(level: level, playerCount: 2).dishTargets,
        [10, 14, 19]);
    expect(
        MatchBalanceResolver.resolve(level: level, playerCount: 6).dishTargets,
        [20, 29, 40]);
    expect(
        MatchBalanceResolver.resolve(
                level: level, playerCount: 1, difficulty: GameDifficulty.easy)
            .dishTargets,
        [5, 7, 9]);
    expect(
        MatchBalanceResolver.resolve(
                level: db.levels.byId('1-1'),
                playerCount: 1,
                difficulty: GameDifficulty.easy)
            .recipePool,
        ['salad']);
    expect(
        MatchBalanceResolver.resolve(
                level: db.levels.byId('6-1'), playerCount: 1)
            .maxPlateIngredients,
        4);
    expect(() => MatchBalanceResolver.resolve(level: level, playerCount: 7),
        throwsArgumentError);
  });
  test('rejects malformed wire configs', () {
    final json = MatchBalanceResolver.resolve(
            level: db.levels.byId('1-1'), playerCount: 1)
        .toJson();
    expect(
        () => ResolvedMatchConfig.fromJson(
            {...json, 'patienceMultiplier': double.nan}),
        throwsFormatException);
    expect(
        () => ResolvedMatchConfig.fromJson({
              ...json,
              'dishTargets': [4, 4, 8]
            }),
        throwsFormatException);
    expect(
        () => ResolvedMatchConfig.fromJson({
              ...json,
              'recipeWeights': [0]
            }),
        throwsFormatException);
  });
  test(
      'balance changes affect content hash and invalid references are rejected',
      () async {
    Future<ContentDatabase> modified(
            String path, void Function(Map<String, dynamic>) edit) =>
        ContentDatabase.loadFrom((asset) async {
          final file = File(asset);
          if (!file.existsSync()) return null;
          final text = file.readAsStringSync();
          if (asset != path) return text;
          final json = jsonDecode(text) as Map<String, dynamic>;
          edit(json);
          return jsonEncode(json);
        });
    final changed = await modified(
        'assets/content/balance/difficulty_profiles.json', (json) {
      json['difficulties']['normal']['patienceMultiplier'] = 1.01;
    });
    expect(changed.contentHash, isNot(db.contentHash));
    await expectLater(
        modified('assets/content/balance/level_balance.json', (json) {
          json['levels']['1-1']['recipePools']['easy'] = ['missing'];
        }),
        throwsA(isA<ContentException>()));
    await expectLater(
        modified('assets/content/balance/party_profiles.json', (json) {
          json['parties'][0]['workload'] = 0;
        }),
        throwsFormatException);
    await expectLater(
        modified('assets/content/progression/campaign.json', (json) {
          json['prerequisites']['1-1'] = ['1-2'];
          json['prerequisites']['1-2'] = ['1-1'];
        }),
        throwsA(isA<ContentException>()));
  });
}
