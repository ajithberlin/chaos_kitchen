part of 'chaos_kitchen_game.dart';

class _Diner {
  _Diner(this.id, this.at);
  final int id;
  Offset at;
  bool walking = true;
  bool facesRight = false;
  bool atPickup = false;
  String? request;

  void walkTo(Offset target, double dt) {
    final delta = target - at;
    final distance = delta.distance;
    walking = distance > 1;
    if (delta.dx.abs() > 1) facesRight = delta.dx > 0;
    at = distance < 1 ? target : at + delta * min(1, dt * 112 / distance);
  }
}

class _PickupSpot {
  _PickupSpot(ChaosKitchenGame game, Station station) {
    final x = station.gx, y = station.gy;
    final grid = game.grid;
    final right = grid.cols - x <= grid.rows - y;
    final directions = [
      if (right) (1, 0),
      (0, 1),
      if (!right) (1, 0),
      (0, -1),
      (-1, 0),
    ];
    final (dx, dy) = directions.firstWhere(
      (d) => grid.walkable(x + d.$1, y + d.$2),
      orElse: () => directions.first,
    );
    counter = game.projection.center(x, y);
    final direction = Offset(
        (dx - dy) * Grid.tileSize.toDouble(), (dx + dy) * Grid.tileSize / 2);
    at = counter + direction * .8;
    // Use the next floor tile when it exists. A nearby wall or worktop
    // keeps the approach and the departure within the first tile.
    approach = counter +
        direction * (grid.walkable(x + 2 * dx, y + 2 * dy) ? 1.65 : 1.34);
  }

  late final Offset counter;
  late final Offset at;
  late final Offset approach;
}

class _Handoff {
  _Handoff(this.delivery, this.spot, this.start, this.age);

  static const duration = 1.4;
  static const _catchTime = .4;
  static const _leaveTime = .64;

  final DeliverySnapshot delivery;
  final _PickupSpot spot;
  final Offset start;
  double age;

  bool get carrying => age >= _catchTime;
  bool get leaving => age >= _leaveTime;
  bool get walking => age < .26 && start != spot.at || leaving;
  bool get facesRight =>
      leaving ? spot.approach.dx > spot.at.dx : spot.counter.dx > spot.at.dx;
  double get opacity => ((duration - age) / .22).clamp(0.0, 1.0);
  double get flight => (age / _catchTime).clamp(0.0, 1.0);
  double get sparkle => (age - _catchTime) / .46;

  Offset get at {
    if (leaving) {
      final t = ((age - _leaveTime) / (duration - _leaveTime)).clamp(0.0, 1.0);
      return Offset.lerp(spot.at, spot.approach, t)!;
    }
    return Offset.lerp(start, spot.at, (age / .26).clamp(0.0, 1.0))!;
  }
}

/// One visual customer per ticket, with a walk-up spot beside each pass.
/// The rest of the line waits on the outer deck.
class _ServiceQueue {
  final people = <int, _Diner>{};
  final deck = <Offset>[];
  final handoffs = <_Handoff>[];
  final _pickups = <int, _PickupSpot>{};
  int _lastDelivery = 0;
  late Offset head;
  late Offset along;
  late Offset away;

  void place(ChaosKitchenGame game) {
    final grid = game.grid;
    final windows = game.stations.where((s) => s.behavior is ServingBehavior);
    for (final window in windows) {
      _pickups[grid.index(window.gx, window.gy)] = _PickupSpot(game, window);
    }
    final window = windows.firstOrNull;
    final cols = grid.cols, rows = grid.rows;
    final x = window?.gx ?? cols - 2, y = window?.gy ?? rows - 2;
    final right = cols - x <= rows - y;
    for (var i = 0; i < (right ? rows : cols); i++) {
      deck.add(game.projection.center(right ? cols : i, right ? i : rows));
    }
    final axis = right ? y + .5 : x + .5;
    final length = right ? rows : cols;
    final dir = axis > length / 2 ? -1.0 : 1.0;
    final step = right ? Offset(0, dir) : Offset(dir, 0);
    final logicalHead =
        right ? Offset(cols + .55, axis) : Offset(axis, rows + .55);
    head = game.projection.project(
        logicalHead.dx * Grid.tileSize, logicalHead.dy * Grid.tileSize);
    final reach = dir < 0 ? axis - .5 : length - .5 - axis;
    final spacing = min(
        23.0, reach * Grid.tileSize / max(1, game.config.maxActiveOrders - 1));
    along = Offset(step.dx - step.dy, (step.dx + step.dy) / 2) * spacing;
    away = Offset(right ? 1 : -1, .5) * 48;
  }

  void advance(
    Iterable<(int, String)> orders,
    List<DeliverySnapshot> deliveries,
    double now,
    double dt,
  ) {
    handoffs.removeWhere((handoff) {
      handoff.age += dt;
      return handoff.age >= _Handoff.duration;
    });
    for (final delivery in deliveries) {
      if (delivery.sequence <= _lastDelivery) continue;
      _lastDelivery = delivery.sequence;
      final spot = _pickups[delivery.stationIndex];
      if (spot == null) continue;
      final guest = people.remove(delivery.orderId);
      var age = max(0.0, now - delivery.servedAt);
      if (age >= _Handoff.duration) continue;
      final previous = handoffs.where((h) => h.spot == spot).lastOrNull;
      if (previous != null) age = min(age, previous.age - .64);
      final start = guest != null &&
              guest.atPickup &&
              (guest.at - spot.at).distance < Grid.tileSize
          ? guest.at
          : spot.approach;
      handoffs.add(_Handoff(delivery, spot, start, age));
    }

    final pickup = _pickups.values.firstOrNull;
    final canApproach = pickup != null &&
        !handoffs
            .any((handoff) => handoff.spot == pickup && handoff.age < 1.20);
    final active = <int>{};
    for (final (index, (id, dish)) in orders.indexed) {
      active.add(id);
      final atPickup = index == 0 && canApproach;
      final seat = atPickup
          ? pickup.at
          : head + along * (index - (canApproach ? 1 : 0)).toDouble();
      final entry = atPickup ? pickup.approach : seat + away;
      final guest = people.putIfAbsent(id, () => _Diner(id, entry));
      // The deck and the counter are separate staging areas on some maps.
      // Walk in from the counter's approach instead of crossing worktops.
      if (guest.atPickup != atPickup) guest.at = entry;
      guest.atPickup = atPickup;
      guest.request = atPickup ? dish : null;
      guest.walkTo(seat, dt);
      if (atPickup && !guest.walking) {
        guest.facesRight = pickup.counter.dx > seat.dx;
      }
    }
    people.removeWhere((id, guest) {
      if (active.contains(id)) return false;
      guest.request = null;
      if (guest.atPickup && pickup != null) {
        guest.walkTo(pickup.approach, dt);
        return !guest.walking;
      }
      guest.walkTo(guest.at + away, dt);
      final displacement = guest.at - head;
      final cross = displacement.dx * along.dy - displacement.dy * along.dx;
      return cross.abs() / along.distance > 52;
    });
  }
}
