import 'dart:math';

import 'package:flame/components.dart';

import '../chaos_kitchen_game.dart';
import '../components/order.dart';
import '../registry/content_database.dart';
import '../registry/recipe_def.dart';
import 'audio_manager.dart';
import 'order_pacing.dart';

/// Spawns and times out customer orders (GDD 4.3).
///
/// Arrival rates, patience and queue capacity come from the resolved match.
/// Boss rush changes pressure without changing the fixed dish objectives.
class OrderSystem extends Component with HasGameReference<ChaosKitchenGame> {
  OrderSystem();

  final List<Order> active = [];
  late final Random _rng = Random(game.config.seed);
  int completedDishes = 0;
  int missedOrders = 0;
  int _created = 0;
  String? _lastRecipe;
  int _consecutive = 0;

  double _spawnTimer = OrderPacing.firstTicketSeconds;
  bool _rushAnnounced = false;

  double get _currentInterval =>
      OrderPacing.interval(game.level, game.config, game.elapsed);

  @override
  void update(double dt) {
    super.update(dt);
    if (game.finished || game.elapsed + dt >= game.level.duration) return;
    if (game.isClient) return;

    final level = game.level;

    if (level.isBoss &&
        !_rushAnnounced &&
        game.elapsed >= level.bossRushTime - 5) {
      _rushAnnounced = true;
      game.showMessage('Rush hour in 5 seconds!');
      AudioManager.instance.playSfx(AudioManager.sfxOrderSpawn, volume: 1.0);
    }

    // Keep one pending arrival when full, never a hidden backlog.
    _spawnTimer = max(0, _spawnTimer - dt);
    if (_spawnTimer <= 0 &&
        active.length < game.config.maxActiveOrders &&
        game.elapsed <= level.duration - game.config.referencePrepSeconds) {
      final recipe = _pickRecipe();
      active.add(Order(recipe,
          id: ++_created,
          patience: max(recipe.timeLimit * game.config.patienceMultiplier,
              game.config.referencePrepSeconds * 1.2)));
      _spawnTimer = _currentInterval;
      AudioManager.instance.playSfx(AudioManager.sfxOrderSpawn);
    }

    // Timeout.
    for (var i = active.length - 1; i >= 0; i--) {
      final o = active[i];
      o.timeLeft -= dt;
      if (o.timeLeft <= 0) {
        active.removeAt(i);
        missedOrders++;
        game.scoring.fail(game.config.timeoutPenalty);
        game.showMessage('Order missed! -${game.config.timeoutPenalty}');
        AudioManager.instance.playSfx(AudioManager.sfxOrderExpire);
      }
    }
  }

  Recipe _pickRecipe() {
    final config = game.config;
    final registry = ContentDatabase.instance!.recipes;
    var index = 0;
    if (_created >= 2) {
      final candidates = [
        for (var i = 0; i < config.recipePool.length; i++)
          if (config.recipePool.length == 1 ||
              _consecutive < 2 ||
              config.recipePool[i] != _lastRecipe)
            i
      ];
      var roll = _rng.nextInt(
          candidates.fold<int>(0, (sum, i) => sum + config.recipeWeights[i]));
      for (final i in candidates) {
        roll -= config.recipeWeights[i];
        if (roll < 0) {
          index = i;
          break;
        }
      }
    }
    final id = config.recipePool[index];
    _consecutive = id == _lastRecipe ? _consecutive + 1 : 1;
    _lastRecipe = id;
    return registry.byId(id);
  }

  /// Validate a served plate against active orders (GDD 4.5).
  ///
  /// PERFECT: exact multiset match -> order completed and removed.
  /// PARTIAL: every item belongs to an order's recipe but the plate is
  ///          incomplete -> no score, order stays open.
  /// WRONG:   matches nothing.
  ServeResult serve(List<String> contents) {
    if (contents.isEmpty) return ServeResult(ServeGrade.wrong);

    // Exact matches first.
    for (var i = 0; i < active.length; i++) {
      final o = active[i];
      if (multisetEquals(contents, o.recipe.required)) {
        active.removeAt(i);
        completedDishes++;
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
