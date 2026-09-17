import 'dart:math';

import 'package:flame/components.dart';

import '../chaos_kitchen_game.dart';
import '../components/order.dart';
import '../registry/content_database.dart';
import '../registry/recipe_def.dart';
import 'audio_manager.dart';

/// Spawns and times out customer orders (GDD 4.3).
///
/// Difficulty ramp: spawn interval lerps from the level's start value to its
/// end value across the level duration. Boss levels double the order rate
/// after [LevelDef.bossRushTime] seconds (GDD 4.7 rush event).
class OrderSystem extends Component with HasGameReference<ChaosKitchenGame> {
  OrderSystem();

  final List<Order> active = [];
  final Random _rng = Random();

  double _spawnTimer = 2.5;
  static const int maxActive = 4;

  /// Penalty applied when an order times out.
  static const int timeoutPenalty = 15;

  bool _rushAnnounced = false;

  double get _currentInterval {
    final level = game.level;
    final t = (game.elapsed / level.duration).clamp(0.0, 1.0);
    var interval = level.orderIntervalStart +
        (level.orderIntervalEnd - level.orderIntervalStart) * t;
    if (level.isBoss && game.elapsed >= level.bossRushTime) {
      interval /= 2;
    }
    return interval;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (game.finished) return;
    if (game.isClient) return;

    final level = game.level;

    if (level.isBoss && !_rushAnnounced && game.elapsed >= level.bossRushTime) {
      _rushAnnounced = true;
      game.showMessage('RUSH HOUR!');
      AudioManager.instance.playSfx(AudioManager.sfxOrderSpawn, volume: 1.0);
    }

    // Spawn.
    _spawnTimer -= dt;
    if (_spawnTimer <= 0) {
      _spawnTimer = _currentInterval;
      if (active.length < maxActive) {
        active.add(Order(_pickRecipe()));
        AudioManager.instance.playSfx(AudioManager.sfxOrderSpawn);
      }
    }

    // Timeout.
    for (var i = active.length - 1; i >= 0; i--) {
      final o = active[i];
      o.timeLeft -= dt;
      if (o.timeLeft <= 0) {
        active.removeAt(i);
        game.scoring.fail(timeoutPenalty);
        game.showMessage('Order missed! -$timeoutPenalty');
        AudioManager.instance.playSfx(AudioManager.sfxOrderExpire);
      }
    }
  }

  Recipe _pickRecipe() {
    final registry = ContentDatabase.instance!.recipes;
    final pool =
        game.level.orderPool.map(registry.byId).toList(growable: false);
    var total = 0;
    for (final r in pool) {
      total += r.weight;
    }
    var roll = _rng.nextInt(total);
    for (final r in pool) {
      roll -= r.weight;
      if (roll < 0) return r;
    }
    return pool.last;
  }

  /// Validate a served plate against active orders (GDD 4.5).
  ///
  /// PERFECT: exact multiset match -> order completed and removed.
  /// PARTIAL: every item belongs to an order's recipe but the plate is
  ///          incomplete -> small score, order stays open.
  /// WRONG:   matches nothing.
  ServeResult serve(List<String> contents) {
    if (contents.isEmpty) return ServeResult(ServeGrade.wrong);

    // Exact matches first.
    for (var i = 0; i < active.length; i++) {
      final o = active[i];
      if (multisetEquals(contents, o.recipe.required)) {
        active.removeAt(i);
        return ServeResult(ServeGrade.perfect,
            order: o, timeFraction: o.fraction);
      }
    }
    // Partial matches.
    for (final o in active) {
      if (contents.length < o.recipe.required.length &&
          isSubsetOfRecipe(contents, o.recipe.required)) {
        return ServeResult(ServeGrade.partial,
            order: o, timeFraction: o.fraction);
      }
    }
    return ServeResult(ServeGrade.wrong);
  }
}
