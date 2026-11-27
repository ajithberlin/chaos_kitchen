import 'dart:ui';

import '../components/station.dart';
import 'grid.dart';
import 'level_def.dart';

/// The station's home cell is its stable network identity. Its visible tray
/// moves between the two ends of a reserved track and pauses at each end.
class ServingCart {
  ServingCart(this.station, MoverDef mover)
      : start = Offset(mover.path.first[0] + .5, mover.path.first[1] + .5),
        end = Offset(mover.path.last[0] + .5, mover.path.last[1] + .5),
        speed = mover.speed;
  final Station station;
  final Offset start, end;
  final double speed;

  Offset position(double elapsed) {
    final transit = (end - start).distance / speed;
    const dwell = 1.5;
    final cycle = elapsed % (2 * (transit + dwell));
    final fraction = cycle < transit + dwell
        ? ((cycle - dwell) / transit).clamp(0.0, 1.0)
        : (1 - (cycle - transit - 2 * dwell) / transit).clamp(0.0, 1.0);
    return Offset.lerp(start, end, fraction)! * Grid.tileSize.toDouble();
  }
}
