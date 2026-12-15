import '../registry/tile_def.dart' show ContentParseException;

/// Static definition of a level (GDD 5.3): ASCII layout + legend, order pool,
/// duration, scoring thresholds, hazard configuration, movers and decor.
///
/// Instances are loaded from `assets/content/levels/*.json` into the
/// `LevelRegistry` (see `ContentDatabase`).
class LevelDef {
  const LevelDef({
    required this.id,
    required this.name,
    required this.legend,
    required this.map,
    required this.orderPool,
    required this.duration,
    required this.starThresholds,
    required this.orderIntervalStart,
    required this.orderIntervalEnd,
    this.tileset = 'kitchen',
    this.worldName = 'Golden Brick Road',
    this.fireEnabled = false,
    this.fireStartTime = 0,
    this.isBoss = false,
    this.bossRushTime = 150,
    this.serviceStops,
    this.movers = const [],
    this.decor = const [],
  });

  final String id; // e.g. '1-1'
  final String name;

  /// Logical tileset family used by the level's art bundle.
  final String tileset;
  final String worldName;

  String get worldId => id.split('-').first;

  /// Maps every char used in [map] to a tile id from the tile registry.
  /// The special target `spawn` marks player spawn tiles (floor underneath).
  final Map<String, String> legend;

  /// ASCII map; every row must be the same length. See [legend] for chars.
  final List<String> map;

  /// Recipe ids available in the weighted order pool.
  final List<String> orderPool;

  /// Level time in seconds.
  final double duration;

  /// [one, two, three] star score thresholds.
  final List<int> starThresholds;

  /// Seconds between order spawns; lerps start -> end across the level.
  final double orderIntervalStart;
  final double orderIntervalEnd;

  final bool fireEnabled;

  /// Seconds into the level before fires can start.
  final double fireStartTime;

  final bool isBoss;

  /// Boss: after this many seconds the order rate doubles.
  final double bossRushTime;

  /// Authored serving-cart routes and timed galley gates.
  final List<MoverDef> movers;
  final ServiceStops? serviceStops;

  /// Anchored decoration effects. Parsed in Phase A, spawned in Phase B.
  final List<DecorDef> decor;

  int starsFor(int score) {
    if (score >= starThresholds[2]) return 3;
    if (score >= starThresholds[1]) return 2;
    if (score >= starThresholds[0]) return 1;
    return 0;
  }

  factory LevelDef.fromJson(Map<String, dynamic> json) {
    final legendRaw = (json['legend'] as Map?)?.cast<String, dynamic>() ??
        (throw ContentParseException('level ${json['id']} missing legend'));
    final mapRaw = (json['map'] as List?) ??
        (throw ContentParseException('level ${json['id']} missing map'));
    final interval =
        (json['orderInterval'] as Map?)?.cast<String, dynamic>() ?? const {};
    final hazards =
        (json['hazards'] as Map?)?.cast<String, dynamic>() ?? const {};
    final fire = (hazards['fire'] as Map?)?.cast<String, dynamic>() ?? const {};
    final boss = (json['boss'] as Map?)?.cast<String, dynamic>() ?? const {};
    final moversRaw = (json['movers'] as List?) ?? const [];
    final decorRaw = (json['decor'] as List?) ?? const [];
    return LevelDef(
      id: json['id'] as String? ??
          (throw ContentParseException('level missing id')),
      name: json['name'] as String? ?? json['id'] as String? ?? '?',
      tileset: json['tileset'] as String? ?? 'kitchen',
      worldName: json['worldName'] as String? ?? 'Golden Brick Road',
      legend: legendRaw.map((key, value) => MapEntry(key, value.toString())),
      map: mapRaw.map((e) => e.toString()).toList(growable: false),
      orderPool: ((json['orderPool'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      duration: (json['duration'] as num?)?.toDouble() ?? 150,
      starThresholds: ((json['starThresholds'] as List?) ?? const [0, 0, 0])
          .map((e) => (e as num).toInt())
          .toList(growable: false),
      orderIntervalStart: (interval['start'] as num?)?.toDouble() ?? 14,
      orderIntervalEnd: (interval['end'] as num?)?.toDouble() ?? 9,
      fireEnabled: fire['enabled'] as bool? ?? false,
      fireStartTime: (fire['startTime'] as num?)?.toDouble() ?? 0,
      isBoss: boss['isBoss'] as bool? ?? false,
      bossRushTime: (boss['rushTime'] as num?)?.toDouble() ?? 150,
      serviceStops: json['serviceStops'] == null
          ? null
          : ServiceStops.fromJson(json['serviceStops'] as Map),
      movers: moversRaw
          .whereType<Map>()
          .map((m) => MoverDef.fromJson(m.cast<String, dynamic>()))
          .toList(growable: false),
      decor: decorRaw
          .whereType<Map>()
          .map((m) => DecorDef.fromJson(m.cast<String, dynamic>()))
          .toList(growable: false),
    );
  }
}

/// A location timetable. Drive wheels, belt animation and the landscape all
/// use the same elapsed travel time, including after a network snapshot.
class ServiceStops {
  const ServiceStops(this.cycle, this.dwell);
  final double cycle, dwell;

  factory ServiceStops.fromJson(Map data) {
    final cycle = data['cycleSeconds'], dwell = data['dwellSeconds'];
    if (cycle is! num ||
        dwell is! num ||
        !cycle.isFinite ||
        !dwell.isFinite ||
        dwell <= 0 ||
        dwell >= cycle) {
      throw ContentParseException('Invalid service stop timetable');
    }
    return ServiceStops(cycle.toDouble(), dwell.toDouble());
  }

  bool stopped(double elapsed) => elapsed % cycle >= cycle - dwell;

  double travelTime(double elapsed) {
    final running = cycle - dwell;
    return (elapsed / cycle).floor() * running +
        (elapsed % cycle).clamp(0.0, running);
  }
}

/// A dynamic obstacle in a level: a moving cart (`mover`) or a timed `door`.
/// Kitchen carts reserve a rail lane. Timed doors reserve a walkable aisle.
class MoverDef {
  const MoverDef({
    required this.id,
    required this.kind,
    this.sprite,
    this.size = const [1, 1],
    this.path = const [],
    this.speed = 1.5,
    this.loop = 'pingpong',
    this.collision = 'solid',
    this.stationRef,
    this.tiles = const [],
    this.rule = const {},
  });

  final String id;

  /// `mover` or `door`.
  final String kind;
  final String? sprite;

  /// AABB size in tiles.
  final List<int> size;

  /// Path waypoints in tile coordinates.
  final List<List<int>> path;

  /// Tiles per second.
  final double speed;

  /// `loop`, `pingpong` or `once`.
  final String loop;

  /// `solid` or `carry`.
  final String collision;

  /// Optional station behavior ref (e.g. `counter`).
  final String? stationRef;

  /// Door: the grid tiles it toggles.
  final List<List<int>> tiles;

  /// Door: open/close rule, e.g. `{type: timer, period: 12, openFor: 6}`.
  final Map<String, dynamic> rule;

  factory MoverDef.fromJson(Map<String, dynamic> json) => MoverDef(
        id: json['id'] as String? ??
            (throw ContentParseException('mover missing id')),
        kind: json['kind'] as String? ?? 'mover',
        sprite: json['sprite'] as String?,
        size: _intPair(json['size'], const [1, 1]),
        path: _intPairList(json['path']),
        speed: (json['speed'] as num?)?.toDouble() ?? 1.5,
        loop: json['loop'] as String? ?? 'pingpong',
        collision: json['collision'] as String? ?? 'solid',
        stationRef: (json['station'] as Map?)?['ref'] as String?,
        tiles: _intPairList(json['tiles']),
        rule: (json['rule'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
}

/// A decorative looping effect anchored to a tile, e.g. steam over a stove.
/// Parsed and stored in Phase A; spawned at level load in Phase B.
class DecorDef {
  const DecorDef({
    required this.effect,
    required this.at,
    this.loop = true,
    this.priority = 5,
    this.mirror = false,
  });

  final String effect;

  /// Tile coordinate [x, y].
  final List<int> at;
  final bool loop;
  final int priority;
  final bool mirror;

  factory DecorDef.fromJson(Map<String, dynamic> json) => DecorDef(
        effect: json['effect'] as String? ??
            (throw ContentParseException('decor missing effect')),
        at: _intPair(json['at'], const [0, 0]),
        loop: json['loop'] as bool? ?? true,
        priority: (json['priority'] as num?)?.toInt() ?? 5,
        mirror: json['mirror'] as bool? ?? false,
      );
}

List<int> _intPair(Object? value, List<int> fallback) {
  if (value is List && value.length >= 2) {
    return [(value[0] as num).toInt(), (value[1] as num).toInt()];
  }
  return fallback;
}

List<List<int>> _intPairList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final e in value)
      if (e is List && e.length >= 2)
        [(e[0] as num).toInt(), (e[1] as num).toInt()],
  ];
}
