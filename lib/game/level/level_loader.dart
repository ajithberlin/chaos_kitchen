import 'grid.dart';
import 'level_def.dart';
import '../components/station.dart';

/// Result of loading a level: grid + stations + spawn tiles.
class LoadedLevel {
  LoadedLevel({
    required this.grid,
    required this.stations,
    required this.p1Spawn,
    required this.p2Spawn,
  });

  final Grid grid;
  final List<Station> stations;
  final List<int> p1Spawn; // [x, y]
  final List<int> p2Spawn;

  Station? stationAt(int x, int y) {
    for (final s in stations) {
      if (s.gx == x && s.gy == y) return s;
    }
    return null;
  }
}

/// Parses the ASCII maps from [LevelDef] into a [Grid] + [Station] list.
class LevelLoader {
  static const Map<String, TileType> _chars = {
    '#': TileType.wall,
    '.': TileType.floorA,
    ',': TileType.floorB,
    'C': TileType.counter,
    'B': TileType.cuttingBoard,
    'S': TileType.stove,
    'K': TileType.sink,
    'T': TileType.crateTomato,
    'P': TileType.cratePatty,
    'U': TileType.crateBun,
    'L': TileType.plateStack,
    'W': TileType.servingWindow,
    'X': TileType.trashBin,
    'R': TileType.dishCrateRamen,
    'Y': TileType.dishCrateSushi,
    'Q': TileType.dishCratePizza,
    'D': TileType.dishRack,
    'p': TileType.platingCounter,
    'c': TileType.servingCloche,
    'a': TileType.sauceTray,
    'E': TileType.coffeeMachine,
    'F': TileType.latteStation,
    'M': TileType.milkshakeBlender,
    'H': TileType.matchaStation,
    'G': TileType.register,
    'N': TileType.menuBoard,
    'V': TileType.pastryCase,
    'J': TileType.shelf,
    'O': TileType.table,
    'h': TileType.chair,
    'b': TileType.booth,
    'q': TileType.plant,
    'l': TileType.pendantLamp,
    'r': TileType.fridge,
    'o': TileType.oven,
    'i': TileType.iceBin,
    't': TileType.staffDoor,
    'A': TileType.cafeDoor,
    'd': TileType.window,
    'g': TileType.coffeeBags,
  };

  static LoadedLevel load(LevelDef def) {
    final rows = def.map.length;
    final cols = def.map.first.length;
    final tiles = List<TileType>.filled(cols * rows, TileType.floorA);
    final stations = <Station>[];
    var p1 = [2, 2];
    var p2 = [cols - 3, rows - 3];

    for (var y = 0; y < rows; y++) {
      final row = def.map[y];
      for (var x = 0; x < cols; x++) {
        final ch = x < row.length ? row[x] : '#';
        if (ch == '1') {
          tiles[y * cols + x] = TileType.floorA;
          p1 = [x, y];
          continue;
        }
        if (ch == '2') {
          tiles[y * cols + x] = TileType.floorA;
          p2 = [x, y];
          continue;
        }
        final t = _chars[ch] ?? TileType.floorA;
        tiles[y * cols + x] = t;
        switch (t) {
          case TileType.counter:
          case TileType.cuttingBoard:
          case TileType.stove:
          case TileType.sink:
          case TileType.crateTomato:
          case TileType.cratePatty:
          case TileType.crateBun:
          case TileType.plateStack:
          case TileType.servingWindow:
          case TileType.trashBin:
          case TileType.dishCrateRamen:
          case TileType.dishCrateSushi:
          case TileType.dishCratePizza:
          case TileType.dishRack:
          case TileType.platingCounter:
          case TileType.servingCloche:
          case TileType.sauceTray:
          case TileType.coffeeMachine:
          case TileType.latteStation:
          case TileType.milkshakeBlender:
          case TileType.matchaStation:
            stations.add(Station(x, y, t));
            break;
          default:
            break;
        }
      }
    }
    return LoadedLevel(
      grid: Grid(cols, rows, tiles),
      stations: stations,
      p1Spawn: p1,
      p2Spawn: p2,
    );
  }
}
