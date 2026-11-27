part of 'chaos_kitchen_game.dart';

class _Diner {
  _Diner(this.id, this.at);
  final int id;
  Offset at;
  bool walking = true;
}

/// One visitor per open ticket. Guests use a customer-side lane along the
/// nearest front edge to the pass. Served and expired tickets free their place.
class _ServiceQueue {
  final people = <int, _Diner>{};
  final deck = <Offset>[];
  late Offset head;
  late Offset along;
  late Offset away;

  void place(ChaosKitchenGame game) {
    final window =
        game.stations.where((s) => s.behavior is ServingBehavior).firstOrNull;
    final cols = game.grid.cols, rows = game.grid.rows;
    final x = window?.gx ?? cols - 2, y = window?.gy ?? rows - 2;
    final right = cols - x <= rows - y;
    for (var i = 0; i < (right ? rows : cols); i++) {
      deck.add(game.projection.center(right ? cols : i, right ? i : rows));
    }
    final axis = right ? y + .5 : x + .5;
    final dir = axis > (right ? rows : cols) / 2 ? -1.0 : 1.0;
    final step = right ? Offset(0, dir) : Offset(dir, 0);
    final logicalHead =
        right ? Offset(cols + .55, axis) : Offset(axis, rows + .55);
    head = game.projection.project(logicalHead.dx * 32, logicalHead.dy * 32);
    along = Offset(step.dx - step.dy, (step.dx + step.dy) / 2) * 23;
    away = Offset(right ? 1 : -1, .5) * 48;
  }

  void advance(Iterable<int> ids, double dt) {
    final seats = <int, int>{for (final (i, id) in ids.indexed) id: i};
    for (final entry in seats.entries) {
      final seat = head + along * entry.value.toDouble();
      people.putIfAbsent(entry.key, () => _Diner(entry.key, seat + away));
    }
    people.removeWhere((id, guest) {
      final index = seats[id];
      final target =
          index == null ? guest.at + away : head + along * index.toDouble();
      final delta = target - guest.at;
      final distance = delta.distance;
      guest.walking = distance > 1;
      if (distance > 0) guest.at += delta * (min(1, dt * 82 / distance));
      if (index != null) return false;
      final displacement = guest.at - head;
      // Projection onto the outward normal to the queue lane.
      final cross = displacement.dx * along.dy - displacement.dy * along.dx;
      return cross.abs() / along.distance > 52;
    });
  }
}
