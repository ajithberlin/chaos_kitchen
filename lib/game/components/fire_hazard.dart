import 'dart:math';

import 'package:flame/components.dart';

import '../chaos_kitchen_game.dart';
import '../systems/audio_manager.dart';

/// Fire hazard (GDD 4.7).
///
/// After [LevelDef.fireStartTime] a random flammable tile ignites every
/// [_igniteInterval] seconds. Every [_spreadInterval] seconds each burning
/// tile has a chance to ignite flammable neighbours (BFS-style frontier
/// expansion). Burning tiles block movement. Players extinguish a fire by
/// standing next to it and holding the interact key for 1 second.
class FireHazard extends Component with HasGameReference<ChaosKitchenGame> {
  FireHazard();

  /// Grid indices currently burning.
  final Set<int> burning = <int>{};

  /// Per-tile extinguish progress (seconds held, need [extinguishTime]).
  final Map<int, double> _extinguishProgress = {};

  late final Random _rng = Random(game.config.seed ^ 0x46495245);

  double _igniteTimer = 8;
  double _spreadTimer = 0;

  static const double _igniteInterval = 22;
  static const double _spreadInterval = 3.0;
  static const double spreadChance = 0.30;
  static const double extinguishTime = 1.0;

  bool isBurning(int x, int y) => burning.contains(game.grid.index(x, y));

  double extinguishFraction(int idx) =>
      (_extinguishProgress[idx] ?? 0) / extinguishTime;

  @override
  void update(double dt) {
    super.update(dt);
    final game = this.game;
    if (game.isClient) return;
    if (game.finished ||
        !game.level.fireEnabled ||
        game.elapsed < game.level.fireStartTime) {
      return;
    }

    _igniteTimer -= dt;
    if (_igniteTimer <= 0) {
      _igniteTimer = _igniteInterval * (0.8 + _rng.nextDouble() * 0.4);
      _igniteRandom();
    }

    _spreadTimer -= dt;
    if (_spreadTimer <= 0) {
      _spreadTimer = _spreadInterval * game.config.fireSpreadMultiplier;
      _spread();
    }
  }

  void _igniteRandom() {
    final grid = game.grid;
    final candidates = <int>[];
    for (var y = 0; y < grid.rows; y++) {
      for (var x = 0; x < grid.cols; x++) {
        final idx = grid.index(x, y);
        if (grid.flammable(x, y) && !burning.contains(idx)) {
          candidates.add(idx);
        }
      }
    }
    if (candidates.isEmpty) return;
    final idx = candidates[_rng.nextInt(candidates.length)];
    burning.add(idx);
    game.showMessage('Fire!');
    AudioManager.instance.playSfx(AudioManager.sfxFireIgnite);
  }

  void _spread() {
    final grid = game.grid;
    final newFires = <int>[];
    // BFS frontier: current burning tiles expand outward one ring per tick.
    final queue = List<int>.of(burning);
    final visited = <int>{...burning};
    while (queue.isNotEmpty) {
      final idx = queue.removeAt(0);
      final x = idx % grid.cols;
      final y = idx ~/ grid.cols;
      const dirs = [
        [1, 0],
        [-1, 0],
        [0, 1],
        [0, -1],
      ];
      for (final d in dirs) {
        final nx = x + d[0];
        final ny = y + d[1];
        final nIdx = grid.index(nx, ny);
        if (visited.contains(nIdx)) continue;
        visited.add(nIdx);
        if (grid.flammable(nx, ny) &&
            !burning.contains(nIdx) &&
            _rng.nextDouble() < spreadChance) {
          newFires.add(nIdx);
        }
      }
    }
    burning.addAll(newFires);
  }

  /// Player holds interact next to fire tile [idx]. Returns true if the
  /// fire went out this frame.
  bool extinguishAt(int idx, double dt) {
    if (!burning.contains(idx)) return false;
    final p = (_extinguishProgress[idx] ?? 0) + dt;
    if (p >= extinguishTime) {
      burning.remove(idx);
      _extinguishProgress.remove(idx);
      return true;
    }
    _extinguishProgress[idx] = p;
    return false;
  }

  /// Reset progress for tiles the player walked away from.
  void releaseAt(int idx) {
    _extinguishProgress.remove(idx);
  }
}
