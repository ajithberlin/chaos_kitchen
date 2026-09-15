import '../level/grid.dart';
import 'item.dart';

/// A station occupies one grid tile and may store a single item.
/// Pure logic class; rendering happens in the world renderer.
class Station {
  Station(this.gx, this.gy, this.type);

  final int gx;
  final int gy;
  final TileType type;

  /// Item resting on this station (counter / board / stove / sink).
  Item? item;

  /// Generic progress: chopping (0..1), washing (0..1), cooking (seconds).
  double progress = 0;

  /// True while a patty is on the stove and cooking.
  bool cooking = false;

  bool get canHoldItem =>
      type == TileType.counter ||
      type == TileType.cuttingBoard ||
      type == TileType.stove ||
      type == TileType.sink ||
      type == TileType.platingCounter ||
      type == TileType.sauceTray;
}

/// Small value type for items lying on the floor (after a throw).
class FloorItem {
  FloorItem(this.gx, this.gy, this.item);
  final int gx;
  final int gy;
  final Item item;
}
