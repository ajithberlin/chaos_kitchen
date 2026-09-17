import 'dart:math' as math;
import '../level/level_def.dart';
import '../registry/content_database.dart';

enum GameDifficulty {
  easy,
  normal,
  hard;

  String get label =>
      switch (this) { easy => 'Easy', normal => 'Normal', hard => 'Hard' };
}

double _positive(dynamic value, String name) {
  if (value is! num || !value.isFinite || value <= 0) {
    throw FormatException('$name must be positive and finite');
  }
  return value.toDouble();
}

int _integer(dynamic value, String name, {int min = 1, int max = 100000}) {
  if (value is! num ||
      !value.isFinite ||
      value != value.roundToDouble() ||
      value < min ||
      value > max) {
    throw FormatException('invalid $name');
  }
  return value.toInt();
}

class ResolvedMatchConfig {
  ResolvedMatchConfig({
    required this.difficulty,
    required this.playerCount,
    required this.seed,
    required this.balanceVersion,
    required List<int> dishTargets,
    required List<String> recipePool,
    required List<int> recipeWeights,
    required this.initialPlates,
    required this.maxActiveOrders,
    required this.patienceMultiplier,
    required this.manualDurationMultiplier,
    required this.burnGraceMultiplier,
    required this.fireSpreadMultiplier,
    required this.rushRate,
    required this.intervalMultiplier,
    required this.wrongPenalty,
    required this.timeoutPenalty,
    required this.referencePrepSeconds,
    required this.maxPlateIngredients,
  })  : dishTargets = List.unmodifiable(dishTargets),
        recipePool = List.unmodifiable(recipePool),
        recipeWeights = List.unmodifiable(recipeWeights) {
    _validate();
  }
  final GameDifficulty difficulty;
  final int playerCount;
  final int seed;
  final String balanceVersion;
  final List<int> dishTargets;
  final List<String> recipePool;
  final List<int> recipeWeights;
  final int initialPlates;
  final int maxActiveOrders;
  final double patienceMultiplier;
  final double manualDurationMultiplier;
  final double burnGraceMultiplier;
  final double fireSpreadMultiplier;
  final double rushRate;
  final double intervalMultiplier;
  final int wrongPenalty;
  final int timeoutPenalty;
  final double referencePrepSeconds;
  final int maxPlateIngredients;
  void _validate() {
    _integer(playerCount, 'playerCount', max: 6);
    if (balanceVersion.isEmpty ||
        dishTargets.length != 3 ||
        recipePool.isEmpty ||
        recipePool.toSet().length != recipePool.length ||
        recipePool.any((e) => e.isEmpty) ||
        recipePool.length != recipeWeights.length) {
      throw const FormatException('invalid match configuration');
    }
    var previous = 0;
    for (final target in dishTargets) {
      if (target <= previous) {
        throw const FormatException('targets must increase');
      }
      previous = target;
    }
    for (final weight in recipeWeights) {
      _integer(weight, 'recipe weight');
    }
    _integer(initialPlates, 'initialPlates', max: 32);
    _integer(maxActiveOrders, 'maxActiveOrders', max: 9);
    _integer(maxPlateIngredients, 'maxPlateIngredients', max: 8);
    _integer(wrongPenalty, 'wrongPenalty', min: 0);
    _integer(timeoutPenalty, 'timeoutPenalty', min: 0);
    _positive(patienceMultiplier, 'patienceMultiplier');
    _positive(manualDurationMultiplier, 'manualDurationMultiplier');
    _positive(burnGraceMultiplier, 'burnGraceMultiplier');
    _positive(fireSpreadMultiplier, 'fireSpreadMultiplier');
    _positive(rushRate, 'rushRate');
    _positive(intervalMultiplier, 'intervalMultiplier');
    _positive(referencePrepSeconds, 'referencePrepSeconds');
  }

  int starsFor(int completed) =>
      dishTargets.where((target) => completed >= target).length;
  Map<String, dynamic> toJson() => {
        'difficulty': difficulty.name,
        'playerCount': playerCount,
        'seed': seed,
        'balanceVersion': balanceVersion,
        'dishTargets': dishTargets,
        'recipePool': recipePool,
        'recipeWeights': recipeWeights,
        'initialPlates': initialPlates,
        'maxActiveOrders': maxActiveOrders,
        'patienceMultiplier': patienceMultiplier,
        'manualDurationMultiplier': manualDurationMultiplier,
        'burnGraceMultiplier': burnGraceMultiplier,
        'fireSpreadMultiplier': fireSpreadMultiplier,
        'rushRate': rushRate,
        'intervalMultiplier': intervalMultiplier,
        'wrongPenalty': wrongPenalty,
        'timeoutPenalty': timeoutPenalty,
        'referencePrepSeconds': referencePrepSeconds,
        'maxPlateIngredients': maxPlateIngredients,
      };
  factory ResolvedMatchConfig.fromJson(Map<String, dynamic> json) {
    try {
      return ResolvedMatchConfig(
        difficulty: GameDifficulty.values.byName(json['difficulty'] as String),
        playerCount: _integer(json['playerCount'], 'playerCount',
            min: 0, max: 2147483647),
        seed: _integer(json['seed'], 'seed', min: -2147483648, max: 2147483647),
        balanceVersion: json['balanceVersion'] as String,
        dishTargets: (json['dishTargets'] as List).cast<int>(),
        recipePool: (json['recipePool'] as List).cast<String>(),
        recipeWeights: (json['recipeWeights'] as List).cast<int>(),
        initialPlates: _integer(json['initialPlates'], 'initialPlates',
            min: 0, max: 2147483647),
        maxActiveOrders: _integer(json['maxActiveOrders'], 'maxActiveOrders',
            min: 0, max: 2147483647),
        patienceMultiplier:
            _positive(json['patienceMultiplier'], 'patienceMultiplier'),
        manualDurationMultiplier: _positive(
            json['manualDurationMultiplier'], 'manualDurationMultiplier'),
        burnGraceMultiplier:
            _positive(json['burnGraceMultiplier'], 'burnGraceMultiplier'),
        fireSpreadMultiplier:
            _positive(json['fireSpreadMultiplier'], 'fireSpreadMultiplier'),
        rushRate: _positive(json['rushRate'], 'rushRate'),
        intervalMultiplier:
            _positive(json['intervalMultiplier'], 'intervalMultiplier'),
        wrongPenalty: _integer(json['wrongPenalty'], 'wrongPenalty',
            min: 0, max: 2147483647),
        timeoutPenalty: _integer(json['timeoutPenalty'], 'timeoutPenalty',
            min: 0, max: 2147483647),
        referencePrepSeconds:
            _positive(json['referencePrepSeconds'], 'referencePrepSeconds'),
        maxPlateIngredients: _integer(
            json['maxPlateIngredients'], 'maxPlateIngredients',
            min: 0, max: 2147483647),
      );
    } catch (error) {
      throw FormatException('invalid resolved match config: $error');
    }
  }
}

class DifficultyProfile {
  DifficultyProfile(Map<String, dynamic> json)
      : values = Map.unmodifiable(json) {
    for (final key in [
      'targetMultiplier',
      'patienceMultiplier',
      'manualDurationMultiplier',
      'burnGraceMultiplier',
      'fireSpreadMultiplier',
      'rushRate',
      'intervalMultiplier'
    ]) {
      _positive(values[key], key);
    }
    for (final key in ['wrongPenalty', 'timeoutPenalty']) {
      _integer(values[key], key, min: 0);
    }
    for (final key in ['capOffset', 'plateOffset']) {
      _integer(values[key], key, min: -1, max: 1);
    }
    final weights = values['weights'];
    if (weights is! List || weights.length != 3) {
      throw const FormatException('three recipe weights required');
    }
    for (final weight in weights) {
      _integer(weight, 'weight');
    }
  }
  final Map<String, dynamic> values;
  double number(String key) => (values[key] as num).toDouble();
  int integer(String key) => (values[key] as num).toInt();
}

class PartyProfile {
  PartyProfile(Map<String, dynamic> json)
      : playerCount = _integer(json['playerCount'], 'playerCount', max: 6),
        workload = _positive(json['workload'], 'workload'),
        cap = _integer(json['cap'], 'cap', max: 9);
  final int playerCount, cap;
  final double workload;
}

class LevelBalanceDef {
  LevelBalanceDef(Map<String, dynamic> json)
      : baseDishTarget = _integer(json['baseDishTarget'], 'baseDishTarget'),
        recipePools = Map.unmodifiable((json['recipePools'] as Map).map(
            (k, v) => MapEntry(k.toString(),
                List<String>.unmodifiable((v as List).cast<String>())))),
        preparationEstimates = Map.unmodifiable(
            (json['preparationEstimates'] as Map).map((k, v) =>
                MapEntry(k.toString(), _positive(v, 'preparation estimate'))));
  final int baseDishTarget;
  final Map<String, List<String>> recipePools;

  /// Provisional authored estimates, not measured service times.
  final Map<String, double> preparationEstimates;
}

class MatchBalanceData {
  MatchBalanceData(
      {required this.version,
      required Map<GameDifficulty, DifficultyProfile> difficulties,
      required Map<int, PartyProfile> parties,
      required Map<String, LevelBalanceDef> levels})
      : difficulties = Map.unmodifiable(difficulties),
        parties = Map.unmodifiable(parties),
        levels = Map.unmodifiable(levels);
  final String version;
  final Map<GameDifficulty, DifficultyProfile> difficulties;
  final Map<int, PartyProfile> parties;
  final Map<String, LevelBalanceDef> levels;
  factory MatchBalanceData.fromJson(Map<String, dynamic> json) =>
      MatchBalanceData(
        version: json['balanceVersion'] as String? ?? 'provisional-v1',
        difficulties: {
          for (final d in GameDifficulty.values)
            d: DifficultyProfile(
                (json['difficulties'] as Map)[d.name] as Map<String, dynamic>)
        },
        parties: {
          for (final p in json['parties'] as List)
            (p['playerCount'] as int): PartyProfile(p as Map<String, dynamic>)
        },
        levels: (json['levels'] as Map? ?? {}).map((k, v) =>
            MapEntry(k.toString(), LevelBalanceDef(v as Map<String, dynamic>))),
      );
  static MatchBalanceData defaults() => MatchBalanceData.fromJson({
        'difficulties': {
          for (final d in GameDifficulty.values)
            d.name: {
              'targetMultiplier': [0.75, 1.0, 1.25][d.index],
              'patienceMultiplier': [1.35, 1.0, 0.85][d.index],
              'manualDurationMultiplier': [0.85, 1.0, 1.0][d.index],
              'burnGraceMultiplier': [1.5, 1.0, 0.8][d.index],
              'fireSpreadMultiplier': [1.5, 1.0, 0.85][d.index],
              'rushRate': [1.15, 1.3, 1.5][d.index],
              'intervalMultiplier': [1.25, 1.0, 0.85][d.index],
              'wrongPenalty': [5, 10, 15][d.index],
              'timeoutPenalty': [8, 15, 20][d.index],
              'capOffset': [-1, 0, 1][d.index],
              'plateOffset': [1, 0, -1][d.index],
              'weights': [
                [5, 3, 1],
                [3, 2, 1],
                [2, 3, 3]
              ][d.index],
            },
        },
        'parties': [
          for (var n = 1; n <= 6; n++)
            {
              'playerCount': n,
              'workload': [1.0, 1.6, 2.1, 2.55, 2.95, 3.3][n - 1],
              'cap': n + 2
            }
        ],
      });
}

class MatchBalanceResolver {
  static ResolvedMatchConfig resolve(
      {required LevelDef level,
      required int playerCount,
      GameDifficulty difficulty = GameDifficulty.normal,
      int seed = 0}) {
    if (playerCount < 1 || playerCount > 6) {
      throw ArgumentError.value(playerCount, 'playerCount', 'must be 1–6');
    }
    final db = ContentDatabase.instance;
    final data = db?.balance ?? MatchBalanceData.defaults();
    final profile = data.difficulties[difficulty]!;
    final party = data.parties[playerCount]!;
    final authored = data.levels[level.id];
    final pool = authored?.recipePools[difficulty.name] ?? level.orderPool;
    final base = (authored?.baseDishTarget ?? 4) *
        profile.number('targetMultiplier') *
        party.workload;
    final one = math.max(1, base.round());
    final two = math.max(one + 1, (base * 1.45).round());
    final three = math.max(two + 1, (base * 2).round());
    final weights = (profile.values['weights'] as List).cast<int>();
    return ResolvedMatchConfig(
      difficulty: difficulty,
      playerCount: playerCount,
      seed: seed,
      balanceVersion: data.version,
      dishTargets: [one, two, three],
      recipePool: pool,
      recipeWeights: [
        for (var i = 0; i < pool.length; i++)
          pool.length == 1
              ? 1
              : i == 0
                  ? weights.first
                  : i == pool.length - 1
                      ? weights.last
                      : weights[1]
      ],
      initialPlates: playerCount + 2 + profile.integer('plateOffset'),
      maxActiveOrders: (party.cap + profile.integer('capOffset')).clamp(2, 9),
      patienceMultiplier: profile.number('patienceMultiplier'),
      manualDurationMultiplier: profile.number('manualDurationMultiplier'),
      burnGraceMultiplier: profile.number('burnGraceMultiplier'),
      fireSpreadMultiplier: profile.number('fireSpreadMultiplier'),
      rushRate: profile.number('rushRate'),
      intervalMultiplier: profile.number('intervalMultiplier'),
      wrongPenalty: profile.integer('wrongPenalty'),
      timeoutPenalty: profile.integer('timeoutPenalty'),
      referencePrepSeconds: pool
          .map((id) => authored?.preparationEstimates[id] ?? 25.0)
          .fold<double>(1, math.max),
      maxPlateIngredients: pool
          .map((id) => db?.recipes.maybe(id)?.required.length ?? 3)
          .fold<int>(1, math.max),
    );
  }
}
