import '../registry/tile_def.dart';
import 'item.dart';

/// A station occupies one grid tile and may store a single item.
/// Pure logic class; rendering happens in the world renderer.
class Station {
  Station(this.gx, this.gy, this.tileDef);

  final int gx;
  final int gy;

  /// The tile definition driving this station's behavior and looks.
  final TileDef tileDef;

  /// Item resting on this station (counter / board / stove / sink).
  Item? item;

  /// Generic progress: chopping (0..1), washing (0..1), cooking (seconds).
  double progress = 0;

  /// True while an item is on a cooker and cooking.
  bool cooking = false;

  bool get canHoldItem => tileDef.canHoldItem;

  StationBehavior? get behavior => tileDef.stationBehavior;
}

/// Small value type for items lying on the floor (after a throw).
class FloorItem {
  FloorItem(this.gx, this.gy, this.item);
  final int gx;
  final int gy;
  final Item item;
}
