import 'package:flame/components.dart' show Vector2;

/// Logical tile types of the kitchen grid.
enum TileType {
  floorA,
  floorB,
  wall,
  counter,
  cuttingBoard,
  stove,
  sink,
  crateTomato,
  cratePatty,
  crateBun,
  plateStack,
  servingWindow,
  trashBin,
  dishCrateRamen,
  dishCrateSushi,
  dishCratePizza,
  dishRack,
  platingCounter,
  servingCloche,
  sauceTray,
  coffeeMachine,
  latteStation,
  milkshakeBlender,
  matchaStation,
  register,
  menuBoard,
  pastryCase,
  shelf,
  table,
  chair,
  booth,
  plant,
  pendantLamp,
  fridge,
  oven,
  iceBin,
  staffDoor,
  cafeDoor,
  window,
  coffeeBags,
}

/// Uniform grid. Logic coordinates are tile indices; rendering multiplies by
/// [tileSize]. Pure Dart, no Flame dependencies beyond Vector2.
class Grid {
  Grid(this.cols, this.rows, this.tiles);

  final int cols;
  final int rows;
  final List<TileType> tiles;

  static const int tileSize = 32;

  bool inside(int x, int y) => x >= 0 && y >= 0 && x < cols && y < rows;

  TileType at(int x, int y) =>
      inside(x, y) ? tiles[y * cols + x] : TileType.wall;

  bool walkable(int x, int y) {
    final t = at(x, y);
    return t == TileType.floorA || t == TileType.floorB;
  }

  /// Tiles that a fire can ignite / spread to (GDD 4.7).
  bool flammable(int x, int y) {
    final t = at(x, y);
    return t == TileType.counter ||
        t == TileType.cuttingBoard ||
        t == TileType.crateTomato ||
        t == TileType.cratePatty ||
        t == TileType.crateBun ||
        t == TileType.dishCrateRamen ||
        t == TileType.dishCrateSushi ||
        t == TileType.dishCratePizza ||
        t == TileType.platingCounter ||
        t == TileType.sauceTray;
  }

  int index(int x, int y) => y * cols + x;

  Vector2 tileTopLeft(int x, int y) =>
      Vector2((x * tileSize).toDouble(), (y * tileSize).toDouble());

  Vector2 tileCenter(int x, int y) =>
      tileTopLeft(x, y) + Vector2.all(tileSize / 2.0);
}
