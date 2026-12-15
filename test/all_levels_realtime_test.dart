import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/player.dart';
import 'package:chaos_kitchen/game/components/station.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/game/systems/match_balance.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/game/registry/tile_def.dart';

/// Fixed simulation step: 60 updates per real second.
const double _dt = 1 / 60;

void main() {
  for (final level in ContentDatabase.instance!.levels.all) {
    for (final difficulty in GameDifficulty.values) {
      testWidgets(
        '${level.id} "${level.name}" clears on ${difficulty.label} (1P)',
        (tester) async => _runShift(tester, level, 1, difficulty),
      );
    }
  }

  testWidgets(
    '1-Boss "Emerald Inferno" plays start-to-finish in realtime (2P)',
    (tester) async {
      await _runShift(
          tester, ContentDatabase.instance!.levels.byId('1-Boss'), 2);
    },
  );
}

/// Boots [level] inside a [GameWidget], then advances the whole level in
/// fixed 1/60s steps while [_Bot] plays the kitchen through real keyboard
/// events. Asserts the shift completes, the result is reported once, and the
/// live systems (orders, scoring, fire, boss rush) behaved.
Future<void> _runShift(WidgetTester tester, LevelDef level, int playerCount,
    [GameDifficulty difficulty = GameDifficulty.normal]) async {
  GameResult? result;
  var finishCount = 0;
  final game = ChaosKitchenGame(
    level: level,
    playerCount: playerCount,
    matchConfig: MatchBalanceResolver.resolve(
        level: level,
        playerCount: playerCount,
        difficulty: difficulty,
        seed: 13),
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
      player.controls.sprintKey,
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
  expect(result!.stars, inInclusiveRange(playerCount == 1 ? 1 : 0, 3),
      reason:
          '${level.id} served ${result!.completedDishes} of ${game.config.dishTargets.first} needed to clear');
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
    if (!_planned) {
      _path = bot.findPath(cur, target) ??
          (throw StateError('No route from $cur to $target'));
      if (_path.isEmpty) _path.add(target);
      _planned = true;
    }
    if (_path.isEmpty) {
      bot.setDesired({});
      return true;
    }
    final center = bot.centerOf(_path.first[0], _path.first[1]);
    final dx = center.x - player.position.x;
    final dy = center.y - player.position.y;
    const eps = 1.5;
    final keys = <LogicalKeyboardKey>{};
    if (dx.abs() > eps) {
      keys.add(dx < 0 ? player.controls.left : player.controls.right);
    }
    if (dy.abs() > eps) {
      keys.add(dy < 0 ? player.controls.up : player.controls.down);
    }
    if (keys.isEmpty) {
      _path.removeAt(0);
      bot.setDesired({});
    } else {
      bot.setDesired({...keys, player.controls.sprintKey});
    }
    return false;
  }
}

class _Tap extends _Action {
  _Tap(this.face);
  final List<int> face;
  bool _pressed = false;
  bool _extinguishing = false;

  @override
  bool tick(_Bot bot, double dt) {
    final grid = bot.p.gridPos;
    if (bot.game.fire.isBurning(grid[0] + face[0], grid[1] + face[1])) {
      bot.setDesired({bot.dirKey(face), bot.p.controls.interact});
      _extinguishing = true;
      return false;
    }
    if (_extinguishing) {
      _extinguishing = false;
      bot.setDesired({});
      return false;
    }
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

  Station? _first(String tileId) {
    for (final s in game.stations) {
      if (s.tileDef.id == tileId) return s;
    }
    return null;
  }

  /// The first station that hands out [itemId] (`plate` for plate stacks).
  Station? _dispenserFor(String itemId) {
    for (final s in game.stations) {
      final b = s.behavior;
      if (b is DispenserBehavior && b.item == itemId) return s;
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

  Station? _emptyCounter(Set<Station> used, [Station? near]) {
    final from = near == null ? p.gridPos : approach(near)!;
    final cands = game.stations
        .where((s) =>
            s.tileDef.id == 'counter' &&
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
        [1, 1],
        [-1, 1],
        [1, -1],
        [-1, -1],
      ];
      for (final d in dirs) {
        final nx = cx + d[0];
        final ny = cy + d[1];
        if (!grid.walkable(nx, ny)) continue;
        if (d[0] != 0 &&
            d[1] != 0 &&
            (!grid.walkable(cx, ny) || !grid.walkable(nx, cy))) {
          continue;
        }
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

    if (game.plates.cleanCount == 0 &&
        p.held == null &&
        game.plates.dirtyTotal > 0) {
      final sink = _first('sink')!;
      return [
        _Move(approach(sink)!),
        _HoldUntil(_faceTo(sink), () => game.plates.cleanCount > 0, 5),
      ];
    }
    var order = active.first;
    for (final o in active) {
      if (o.recipe.required.length < order.recipe.required.length ||
          (o.recipe.required.length == order.recipe.required.length &&
              o.timeLeft > order.timeLeft)) {
        order = o;
      }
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
          final trash = _first('trash_bin');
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
        final trash = _first('trash_bin');
        final ta = trash == null ? null : approach(trash);
        if (trash == null || ta == null) return null;
        actions.add(_Move(ta));
        actions.add(_Tap([trash.gx - ta[0], trash.gy - ta[1]]));
      }
    }

    // Prepare every ingredient on its own station.
    List<_Action>? collectFromStove;
    for (final itemId in recipe.required) {
      if (itemId == 'tomato_chopped') {
        final crate = _dispenserFor('tomato_raw');
        final board = _first('cutting_board');
        if (crate == null || board == null) return null;
        if (!_fetchPlace(actions, crate, board)) return null;
        final bf = _faceTo(board);
        actions.add(
            _HoldUntil(bf, () => board.item?.itemId == 'tomato_chopped', 8));
        prepared.add(_Prepared(board, bf));
      } else if (ContentDatabase.instance!.items.all.any(
          (item) => item.cookStages.any((stage) => stage.becomes == itemId))) {
        final raw = ContentDatabase.instance!.items.all.firstWhere(
            (item) => item.cookStages.any((stage) => stage.becomes == itemId));
        final crate = _dispenserFor(raw.id);
        final cookers =
            game.stations.where((s) => s.behavior is CookerBehavior);
        final stove = cookers.isEmpty ? null : cookers.first;
        if (crate == null || stove == null) return null;
        final counter = _emptyCounter(used, stove);
        if (counter == null) return null;
        used.add(counter);
        if (!_fetchPlace(actions, crate, stove)) return null;
        final sf = _faceTo(stove);
        final ca = approach(counter);
        if (ca == null) return null;
        collectFromStove = [
          _Move(approach(stove)!),
          _WaitUntil(() => stove.item?.itemId == itemId, 15),
          _Tap(sf),
          _Move(ca),
          _Tap([counter.gx - ca[0], counter.gy - ca[1]]),
        ];
        prepared
            .add(_Prepared(counter, [counter.gx - ca[0], counter.gy - ca[1]]));
      } else {
        // Anything else (bun, drinks, ready dishes) comes from a dispenser.
        final crate = _dispenserFor(itemId);
        if (crate == null) return null;
        final counter = _emptyCounter(used, crate);
        if (counter == null) return null;
        used.add(counter);
        if (!_fetchPlace(actions, crate, counter)) return null;
        final ca = approach(counter);
        if (ca == null) return null;
        prepared
            .add(_Prepared(counter, [counter.gx - ca[0], counter.gy - ca[1]]));
        // Stage one side during the cook window, then take the pan off heat.
        if (collectFromStove != null) {
          actions.addAll(collectFromStove);
          collectFromStove = null;
        }
      }
    }
    if (collectFromStove != null) actions.addAll(collectFromStove);

    // Acquire a clean plate.
    if (plateStation != null) {
      final pa = approach(plateStation);
      if (pa == null) return null;
      actions.add(_Move(pa));
      actions.add(_Tap([plateStation.gx - pa[0], plateStation.gy - pa[1]]));
    } else {
      final stack = _dispenserFor('plate');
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
    final win = _first('serving_window');
    if (win == null) return null;
    final wa = approach(win);
    if (wa == null) return null;
    actions.add(_Move(wa));
    actions.add(_Tap([win.gx - wa[0], win.gy - wa[1]]));

    return actions;
  }
}
