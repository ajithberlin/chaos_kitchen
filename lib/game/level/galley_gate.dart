import 'dart:ui';

import 'grid.dart';
import 'level_def.dart';

/// A retractable aisle barrier driven by the shared shift clock.
class GalleyGate {
  GalleyGate(this.col, this.row, this.period, this.openFor)
      : footprint = Rect.fromLTWH(
            col * Grid.tileSize.toDouble(),
            row * Grid.tileSize.toDouble(),
            Grid.tileSize.toDouble(),
            Grid.tileSize.toDouble());

  final int col, row;
  final double period, openFor;
  final Rect footprint;

  bool scheduledClosed(double elapsed) => elapsed % period >= openFor;

  static Iterable<GalleyGate> load(LevelDef level) sync* {
    for (final mover in level.movers) {
      if (mover.kind != 'door' || mover.rule['type'] != 'timer') continue;
      final period = (mover.rule['period'] as num).toDouble();
      final openFor = (mover.rule['openFor'] as num).toDouble();
      for (final cell in mover.tiles) {
        yield GalleyGate(cell[0], cell[1], period, openFor);
      }
    }
  }
}
