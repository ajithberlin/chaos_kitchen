import 'dart:ui';
import 'grid.dart';

/// Logical positions are square-grid pixels. A 32-unit step on either axis
/// travels 32 pixels sideways and 16 down on the diamond.
class IsometricProjection {
  const IsometricProjection(this.cols, this.rows);
  final int cols;
  final int rows;

  Offset project(double x, double y) =>
      Offset(rows * Grid.tileSize + x - y, (x + y) / 2);

  static Offset groundDirection(double screenX, double screenY) =>
      Offset(screenY + screenX / 2, screenY - screenX / 2);

  Offset center(int col, int row) =>
      project((col + .5) * Grid.tileSize, (row + .5) * Grid.tileSize);

  Rect get bounds {
    final width = (cols + rows) * Grid.tileSize.toDouble();
    // Leave clearance for held dishes at the back rail and the platform base.
    return Rect.fromLTRB(-45, -48, width + 45, width / 2 + 42);
  }
}
