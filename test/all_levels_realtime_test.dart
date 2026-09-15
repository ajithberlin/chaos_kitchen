import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/components/player.dart';
import 'package:chaos_kitchen/game/components/station.dart';
import 'package:chaos_kitchen/game/level/grid.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';

/// Fixed simulation step: 60 updates per real second.
const double _dt = 1 / 60;

void main() {
  for (final level in Levels.world1) {
    testWidgets(
      '${level.id} "${level.name}" plays start-to-finish in realtime (1P)',
      (tester) async {
        await _runShift(tester, level, 1);
      },
    );
  }

  testWidgets(
    '1-Boss "Dinner Inferno" plays start-to-finish in realtime (2P)',
    (tester) async {
      await _runShift(tester, Levels.world1.last, 2);
    },
  );
}

/// Boots [level] inside a [GameWidget], then advances the whole level in
/// fixed 1/60s steps while [_Bot] plays the kitchen through real keyboard
/// events. Asserts the shift completes, the result is reported once, and the
/// live systems (orders, scoring, fire, boss rush) behaved.
Future<void> _runShift(
  WidgetTester tester,
  LevelDef level,
  int playerCount,
) async {
  GameResult? result;
  var finishCount = 0;
  final game = ChaosKitchenGame(
    level: level,
    playerCount: playerCount,
    onFinished: (r) {
      result = r;
      finishCount++;
    },
  );

  await tester.runAsync(() async {
    await tester.pumpWidget(GameWidget<ChaosKitchenGame>(game: game));
    await tester.pump();
    await game.toBeLoaded();
    await game.ready();
  });
  // Focus the GameWidget so the keyboard events reach the Flame game.
  await tester.tap(find.byType(GameWidget<ChaosKitchenGame>));
  await tester.pump();
  for (final player in game.players) {
    for (final key in <LogicalKeyboardKey>[
      player.controls.left,
      player.controls.right,
      player.controls.up,
      player.controls.down,
      player.controls.interact,
      player.controls.throwKey,
    ]) {
      await tester.sendKeyUpEvent(key);
    }
  }

  final bot = _Bot(game);
  var sawOrder = false;
  var sawFire = false;
  var sawPerfectServe = false;
  var sawRush = false;

  final maxFrames = ((level.duration + 15) * 60).ceil();
  for (var frame = 0; frame < maxFrames && !game.finished; frame++) {
    bot.tick(_dt);
    await bot.flush(tester);
    game.update(_dt);

    if ((level.id == '1-5' || level.id == '1-6') && frame % 60 == 0) {
      final first = bot._queue.isEmpty ? null : bot._queue.first;
      print('DISH DEBUG ${level.id} t=${game.elapsed.toStringAsFixed(1)} '
          'pos=${game.players.first.gridPos} px=${game.players.first.position} '
          'moving=${game.players.first.moving} held=${game.players.first.held?.kind} '
          'down=${bot._down} desired=${bot._desired} '
          'queue=${bot._queue.map((a) => a.runtimeType).toList()} '
          'target=${first is _Move ? first.target : null}');
    }

    if (game.orders.active.isNotEmpty) sawOrder = true;
    if (game.fire.burning.isNotEmpty) sawFire = true;
    if (game.scoring.combo > 0) sawPerfectServe = true;
    if (level.isBoss && game.elapsed >= level.bossRushTime) sawRush = true;
  }

  expect(game.finished, isTrue, reason: 'the level clock should run out');
  expect(finishCount, 1, reason: 'onFinished must fire exactly once');
  expect(result, isNotNull);
  expect(result!.level.id, level.id);
  expect(result!.score, greaterThanOrEqualTo(0));
  expect(result!.stars, inInclusiveRange(0, 3));
  expect(game.elapsed, greaterThanOrEqualTo(level.duration - 1e-6));

  expect(sawOrder, isTrue, reason: 'orders should spawn during the shift');
  expect(
    sawPerfectServe,
    isTrue,
    reason: 'the autoplay bot should complete at least one order',
  );
  if (level.fireEnabled) {
    expect(
      sawFire,
      isTrue,
      reason: 'fires should ignite after ${level.fireStartTime}s',
    );
  }
  if (level.isBoss) {
    expect(sawRush, isTrue, reason: 'the boss rush window should be reached');
  }
}

// ---------------------------------------------------------------------------
// Autoplay bot: walks the grid with real key events and cooks the active
// order. It plans a full recipe (fetch -> prep -> plate -> combine -> serve)
// and replans whenever a shift is done.
// ---------------------------------------------------------------------------

class _Prepared {
  _Prepared(this.station, this.face);
  final Station station;
  final List<int> face;
}

abstract class _Action {
  /// Returns true when the action has finished.
  bool tick(_Bot bot, double dt);
}

class _Move extends _Action {
  _Move(this.target);
  final List<int> target;
  List<List<int>> _path = [];
  bool _planned = false;

  @override
  bool tick(_Bot bot, double dt) {
    final player = bot.p;
    final cur = player.gridPos;
    if (cur[0] == target[0] && cur[1] == target[1]) {
      player.position = bot.centerOf(target[0], target[1]);
      bot.setDesired({});
      return true;
    }
    if (!_planned) {
      _path = bot.findPath(cur, target) ?? [];
      _planned = true;
    }
    if (_path.isEmpty) {
      bot.setDesired({});
      return true; // unreachable: give up instead of hanging
    }
    final center = bot.centerOf(_path.first[0], _path.first[1]);
    final dx = center.x - player.position.x;
    final dy = center.y - player.position.y;
    const eps = 1.5;
    final keys = <LogicalKeyboardKey>{};
    if (dx.abs() > eps) {
      keys.add(dx < 0 ? player.controls.left : player.controls.right);
    } else if (dy.abs() > eps) {
      keys.add(dy < 0 ? player.controls.up : player.controls.down);
    }
    if (keys.isEmpty) {
      player.position = center; // settle exactly on the tile centre
      _path.removeAt(0);
      bot.setDesired({});
    } else {
      bot.setDesired(keys);
    }
    return false;
  }
}

class _Tap extends _Action {
  _Tap(this.face);
  final List<int> face;
  bool _pressed = false;

  @override
  bool tick(_Bot bot, double dt) {
    if (!_pressed) {
      bot.setDesired({bot.dirKey(face), bot.p.controls.interact});
      _pressed = true;
      return false;
    }
    bot.setDesired({});
    return true;
  }
}

class _HoldUntil extends _Action {
  _HoldUntil(this.face, this.done, this.maxSeconds);
  final List<int> face;
  final bool Function() done;
  final double maxSeconds;
  double _elapsed = 0;

  @override
  bool tick(_Bot bot, double dt) {
    _elapsed += dt;
    if (done() || _elapsed >= maxSeconds) {
      bot.setDesired({});
      return true;
    }
    bot.setDesired({bot.dirKey(face), bot.p.controls.interact});
    return false;
  }
}

class _WaitUntil extends _Action {
  _WaitUntil(this.done, this.maxSeconds);
  final bool Function() done;
  final double maxSeconds;
  double _elapsed = 0;

  @override
  bool tick(_Bot bot, double dt) {
    _elapsed += dt;
    bot.setDesired({});
    return done() || _elapsed >= maxSeconds;
  }
}

class _Bot {
  _Bot(this.game);
  final ChaosKitchenGame game;

  Player get p => game.players.first;

  final Set<LogicalKeyboardKey> _down = {};
  final Set<LogicalKeyboardKey> _desired = {};
  final List<_Action> _queue = [];

  void setDesired(Set<LogicalKeyboardKey> keys) {
    _desired
      ..clear()
      ..addAll(keys);
  }

  LogicalKeyboardKey dirKey(List<int> face) {
    final c = p.controls;
    if (face[0] < 0) return c.left;
    if (face[0] > 0) return c.right;
    if (face[1] < 0) return c.up;
    return c.down;
  }

  /// Diff the desired key set against what is physically held and send the
  /// key events to the focused GameWidget.
  Future<void> flush(WidgetTester tester) async {
    for (final k in _down.toList()) {
      if (!_desired.contains(k)) {
        await tester.sendKeyUpEvent(k);
        _down.remove(k);
      }
    }
    for (final k in _desired.toList()) {
      if (!_down.contains(k)) {
        await tester.sendKeyDownEvent(k);
        _down.add(k);
      }
    }
  }

  void tick(double dt) {
    if (_queue.isEmpty) {
      final plan = _buildPlan();
      if (plan == null || plan.isEmpty) {
        setDesired({});
        return;
      }
      _queue.addAll(plan);
    }
    var guard = 0;
    while (_queue.isNotEmpty && guard++ < 16) {
      if (_queue.first.tick(this, dt)) {
        _queue.removeAt(0);
      } else {
        break;
      }
    }
    if (_queue.isEmpty) setDesired({});
  }

  // --- world helpers -------------------------------------------------------

  Vector2 centerOf(int x, int y) =>
      game.grid.tileCenter(x, y) +
      Vector2(ChaosKitchenGame.worldOffsetX, ChaosKitchenGame.worldOffsetY);

  Station? _first(TileType type) {
    for (final s in game.stations) {
      if (s.type == type) return s;
    }
    return null;
  }

  /// A walkable tile orthogonally adjacent to [s], nearest to the player.
  List<int>? approach(Station s) {
    const dirs = [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1],
    ];
    final cands = <List<int>>[];
    for (final d in dirs) {
      final nx = s.gx + d[0];
      final ny = s.gy + d[1];
      if (game.grid.walkable(nx, ny)) cands.add([nx, ny]);
    }
    if (cands.isEmpty) return null;
    final from = p.gridPos;
    cands.sort((a, b) => _dist(from, a).compareTo(_dist(from, b)));
    return cands.first;
  }

  List<int> _faceTo(Station s) {
    final a = approach(s)!;
    return [s.gx - a[0], s.gy - a[1]];
  }

  Station? _emptyCounter(Set<Station> used) {
    final from = p.gridPos;
    final cands = game.stations
        .where((s) =>
            s.type == TileType.counter &&
            s.item == null &&
            !used.contains(s) &&
            approach(s) != null)
        .toList();
    if (cands.isEmpty) return null;
    cands.sort((a, b) =>
        _dist(from, approach(a)!).compareTo(_dist(from, approach(b)!)));
    return cands.first;
  }

  List<List<int>>? findPath(List<int> from, List<int> to) {
    final grid = game.grid;
    final cols = grid.cols;
    final start = from[1] * cols + from[0];
    final goal = to[1] * cols + to[0];
    if (start == goal) return [];
    final prev = <int, int>{};
    final seen = <int>{start};
    final queue = <int>[start];
    var found = false;
    while (queue.isNotEmpty) {
      final cur = queue.removeAt(0);
      if (cur == goal) {
        found = true;
        break;
      }
      final cx = cur % cols;
      final cy = cur ~/ cols;
      const dirs = [
        [1, 0],
        [-1, 0],
        [0, 1],
        [0, -1],
      ];
      for (final d in dirs) {
        final nx = cx + d[0];
        final ny = cy + d[1];
        if (!grid.walkable(nx, ny)) continue;
        final ni = ny * cols + nx;
        if (seen.add(ni)) {
          prev[ni] = cur;
          queue.add(ni);
        }
      }
    }
    if (!found) return null;
    final path = <List<int>>[];
    var cur = goal;
    while (cur != start) {
      path.add([cur % cols, cur ~/ cols]);
      cur = prev[cur]!;
    }
    return path.reversed.toList();
  }

  int _dist(List<int> from, List<int> to) {
    final path = findPath(from, to);
    return path == null ? 1 << 30 : path.length;
  }

  // --- planning ------------------------------------------------------------

  bool _fetchPlace(List<_Action> actions, Station from, Station to) {
    final fa = approach(from);
    if (fa == null) return false;
    actions.add(_Move(fa));
    actions.add(_Tap([from.gx - fa[0], from.gy - fa[1]]));
    final ta = approach(to);
    if (ta == null) return false;
    actions.add(_Move(ta));
    actions.add(_Tap([to.gx - ta[0], to.gy - ta[1]]));
    return true;
  }

  /// Builds a task list that prepares and serves one active order. Returns
  /// null when there is no order yet or the map lacks a required station.
  List<_Action>? _buildPlan() {
    final active = game.orders.active;
    if (active.isEmpty) return null;

    var order = active.first;
    for (final o in active) {
      if (o.timeLeft > order.timeLeft) order = o;
    }
    final recipe = order.recipe;

    final actions = <_Action>[];
    final used = <Station>{};
    final prepared = <_Prepared>[];

    // Free the hands: wash/scrape a held plate and park it on a counter.
    final held = p.held;
    Station? plateStation;
    if (held != null) {
      if (held.isPlate) {
        if (held.dirty) {
          final trash = _first(TileType.trashBin);
          final ta = trash == null ? null : approach(trash);
          if (trash == null || ta == null) return null;
          actions.add(_Move(ta));
          actions.add(_Tap([trash.gx - ta[0], trash.gy - ta[1]]));
        }
        final counter = _emptyCounter(used);
        if (counter == null) return null;
        used.add(counter);
        final ca = approach(counter);
        if (ca == null) return null;
        actions.add(_Move(ca));
        actions.add(_Tap([counter.gx - ca[0], counter.gy - ca[1]]));
        plateStation = counter;
      } else {
        final trash = _first(TileType.trashBin);
        final ta = trash == null ? null : approach(trash);
        if (trash == null || ta == null) return null;
        actions.add(_Move(ta));
        actions.add(_Tap([trash.gx - ta[0], trash.gy - ta[1]]));
      }
    }

    // Prepare every ingredient on its own station.
    for (final kind in recipe.required) {
      if (kind == ItemKind.tomatoChopped) {
        final crate = _first(TileType.crateTomato);
        final board = _first(TileType.cuttingBoard);
        if (crate == null || board == null) return null;
        if (!_fetchPlace(actions, crate, board)) return null;
        final bf = _faceTo(board);
        actions.add(_HoldUntil(
            bf, () => board.item?.kind == ItemKind.tomatoChopped, 8));
        prepared.add(_Prepared(board, bf));
      } else if (kind == ItemKind.pattyCooked) {
        final crate = _first(TileType.cratePatty);
        final stove = _first(TileType.stove);
        if (crate == null || stove == null) return null;
        final counter = _emptyCounter(used);
        if (counter == null) return null;
        used.add(counter);
        if (!_fetchPlace(actions, crate, stove)) return null;
        final sf = _faceTo(stove);
        actions.add(
            _WaitUntil(() => stove.item?.kind == ItemKind.pattyCooked, 15));
        actions.add(_Tap(sf));
        final ca = approach(counter);
        if (ca == null) return null;
        actions.add(_Move(ca));
        actions.add(_Tap([counter.gx - ca[0], counter.gy - ca[1]]));
        prepared
            .add(_Prepared(counter, [counter.gx - ca[0], counter.gy - ca[1]]));
      } else if (kind == ItemKind.bun) {
        final crate = _first(TileType.crateBun);
        if (crate == null) return null;
        final counter = _emptyCounter(used);
        if (counter == null) return null;
        used.add(counter);
        if (!_fetchPlace(actions, crate, counter)) return null;
        final ca = approach(counter);
        if (ca == null) return null;
        prepared
            .add(_Prepared(counter, [counter.gx - ca[0], counter.gy - ca[1]]));
      } else if (kind == ItemKind.coffee ||
          kind == ItemKind.latte ||
          kind == ItemKind.milkshake ||
          kind == ItemKind.matchaLatte ||
          kind == ItemKind.ramen ||
          kind == ItemKind.sushi ||
          kind == ItemKind.pizza) {
        final sourceType = switch (kind) {
          ItemKind.coffee => TileType.coffeeMachine,
          ItemKind.latte => TileType.latteStation,
          ItemKind.milkshake => TileType.milkshakeBlender,
          ItemKind.matchaLatte => TileType.matchaStation,
          ItemKind.ramen => TileType.dishCrateRamen,
          ItemKind.sushi => TileType.dishCrateSushi,
          ItemKind.pizza => TileType.dishCratePizza,
          _ => TileType.dishCrateRamen,
        };
        final crate = _first(sourceType);
        if (crate == null) return null;
        final counter = _emptyCounter(used);
        if (counter == null) return null;
        used.add(counter);
        if (!_fetchPlace(actions, crate, counter)) return null;
        final ca = approach(counter);
        if (ca == null) return null;
        prepared
            .add(_Prepared(counter, [counter.gx - ca[0], counter.gy - ca[1]]));
      } else {
        return null;
      }
    }

    // Acquire a clean plate.
    if (plateStation != null) {
      final pa = approach(plateStation);
      if (pa == null) return null;
      actions.add(_Move(pa));
      actions.add(_Tap([plateStation.gx - pa[0], plateStation.gy - pa[1]]));
    } else {
      final stack = _first(TileType.plateStack) ?? _first(TileType.dishRack);
      if (stack == null) return null;
      final sa = approach(stack);
      if (sa == null) return null;
      actions.add(_Move(sa));
      actions.add(_Tap([stack.gx - sa[0], stack.gy - sa[1]]));
    }

    // Combine the prepared ingredients onto the plate.
    for (final pr in prepared) {
      final pa = approach(pr.station);
      if (pa == null) return null;
      actions.add(_Move(pa));
      actions.add(_Tap(pr.face));
    }

    // Serve at the window.
    final win = _first(TileType.servingWindow);
    if (win == null) return null;
    final wa = approach(win);
    if (wa == null) return null;
    actions.add(_Move(wa));
    actions.add(_Tap([win.gx - wa[0], win.gy - wa[1]]));

    return actions;
  }
}
