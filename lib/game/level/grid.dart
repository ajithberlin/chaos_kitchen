import 'package:flame/components.dart' show Vector2;
import 'package:flutter/foundation.dart' show debugPrint;

import '../registry/content_database.dart';
import '../registry/tile_def.dart';

/// Uniform grid of tile ids. Logic coordinates are tile indices; rendering
/// multiplies by [tileSize]. Tile properties (walkable, flammable, ...) come
/// from the [TileRegistry], not from this class.
class Grid {
  Grid(this.cols, this.rows, this.tiles, {TileRegistry? registry})
      : _registry = registry ?? ContentDatabase.instance?.tiles;

  final int cols;
  final int rows;
  final List<String> tiles;
  final TileRegistry? _registry;

  static const int tileSize = 32;

  /// Bumped on every mutation so renderers can cache per revision.
  int revision = 0;

  final Set<String> _warnedUnknown = <String>{};

  bool inside(int x, int y) => x >= 0 && y >= 0 && x < cols && y < rows;

  /// Tile id at (x, y); out of bounds reads as a wall.
  String at(int x, int y) => inside(x, y) ? tiles[y * cols + x] : 'wall';

  /// Replaces the tile at (x, y) — doors and other dynamic content (Phase B).
  void setTile(int x, int y, String tileId) {
    if (!inside(x, y)) return;
    if (tiles[y * cols + x] == tileId) return;
    tiles[y * cols + x] = tileId;
    revision++;
  }

  bool walkable(int x, int y) => _defAt(x, y)?.walkable ?? false;

  /// Tiles that a fire can ignite / spread to (GDD 4.7).
  bool flammable(int x, int y) => _defAt(x, y)?.flammable ?? false;

  /// Unknown ids behave like walls: not walkable, not flammable, warn once.
  TileDef? _defAt(int x, int y) {
    final id = at(x, y);
    final registry = _registry;
    if (registry == null) return null;
    final def = registry.maybe(id);
    if (def == null && _warnedUnknown.add(id)) {
      debugPrint('Grid: unknown tile id "$id" at ($x, $y); treating as wall');
    }
    return def;
  }

  int index(int x, int y) => y * cols + x;

  Vector2 tileTopLeft(int x, int y) =>
      Vector2((x * tileSize).toDouble(), (y * tileSize).toDouble());

  Vector2 tileCenter(int x, int y) =>
      tileTopLeft(x, y) + Vector2.all(tileSize / 2.0);
}
