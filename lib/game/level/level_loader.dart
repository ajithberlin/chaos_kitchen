import '../registry/content_database.dart';
import '../level/level_def.dart';
import 'grid.dart';
import '../components/station.dart';

/// Result of loading a level: grid + stations + spawn tiles.
class LoadedLevel {
  LoadedLevel({
    required this.grid,
    required this.stations,
    required this.p1Spawn,
    required this.p2Spawn,
    this.movers = const [],
    this.decor = const [],
  });

  final Grid grid;
  final List<Station> stations;
  final List<int> p1Spawn; // [x, y]
  final List<int> p2Spawn;

  /// Dynamic obstacles and decoration parsed from the level file.
  /// Consumed by the game in Phase B.
  final List<MoverDef> movers;
  final List<DecorDef> decor;

  Station? stationAt(int x, int y) {
    for (final s in stations) {
      if (s.gx == x && s.gy == y) return s;
    }
    return null;
  }
}

/// Parses the ASCII map + legend of a [LevelDef] into a [Grid] + [Station]
/// list. Tile semantics come entirely from the [TileRegistry].
class LevelLoader {
  static LoadedLevel load(LevelDef def, {ContentDatabase? content}) {
    final db = content ?? ContentDatabase.instance;
    if (db == null) {
      throw StateError(
          'ContentDatabase not loaded; call loadGameContent() first');
    }
    final rows = def.map.length;
    final cols = def.map.first.length;
    final tiles = List<String>.filled(cols * rows, 'floor_a');
    final stations = <Station>[];
    final spawns = <List<int>>[];

    for (var y = 0; y < rows; y++) {
      final row = def.map[y];
      for (var x = 0; x < cols; x++) {
        final ch = x < row.length ? row[x] : '#';
        final target = def.legend[ch] ?? 'floor_a';
        if (target == 'spawn') {
          tiles[y * cols + x] = 'floor_a';
          spawns.add([x, y]);
          continue;
        }
        final tileDef = db.tiles.maybe(target);
        if (tileDef == null) {
          // Unknown content id: leave a floor tile and let validation tooling
          // report it (the loader must never crash a running game).
          tiles[y * cols + x] = 'floor_a';
          continue;
        }
        tiles[y * cols + x] = tileDef.id;
        if (tileDef.needsStation) stations.add(Station(x, y, tileDef));
      }
    }
    return LoadedLevel(
      grid: Grid(cols, rows, tiles, registry: db.tiles),
      stations: stations,
      p1Spawn: spawns.isNotEmpty ? spawns[0] : [2, 2],
      p2Spawn: spawns.length > 1 ? spawns[1] : [cols - 3, rows - 3],
      movers: def.movers,
      decor: def.decor,
    );
  }
}
