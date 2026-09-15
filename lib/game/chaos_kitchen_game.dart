import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../ui/hud.dart';
import 'assets_manifest.dart';
import 'components/animation_effect.dart';
import 'components/fire_hazard.dart';
import 'components/item.dart';
import 'components/order.dart';
import 'components/player.dart';
import 'components/station.dart';
import 'components/thrown_item.dart';
import 'level/grid.dart';
import 'level/level_def.dart';
import 'level/level_loader.dart';
import 'recipes.dart';
import 'systems/order_system.dart';
import 'systems/scoring.dart';

/// Result passed back to Flutter when the level ends.
class GameResult {
  GameResult({required this.level, required this.score, required this.stars});
  final LevelDef level;
  final int score;
  final int stars;
}

/// Root Flame game: grid logic, movement, interaction, systems, HUD bridge.
///
/// Conservative Flame usage only: FlameGame + KeyboardEvents +
/// PositionComponent/SpriteAnimationComponent + manual canvas rendering.
class ChaosKitchenGame extends FlameGame with KeyboardEvents {
  ChaosKitchenGame({
    required this.level,
    required this.playerCount,
    required this.onFinished,
  });

  final LevelDef level;
  final int playerCount;
  final void Function(GameResult result) onFinished;

  /// Pixel offset of the grid inside the world. The HUD is a translucent
  /// Flutter overlay on top of the full-screen camera, so no strip is reserved.
  static const double worldOffsetX = 0;
  static const double worldOffsetY = 0;

  // --- State ---
  late AssetManifest manifest;
  late Grid grid;
  late LoadedLevel levelData;
  final List<Station> stations = [];
  final List<Player> players = [];
  final List<FloorItem> floorItems = [];
  final Map<int, GameAnimationEffect> _stationEffects =
      <int, GameAnimationEffect>{};
  final Map<int, String> _desiredStationEffects = <int, String>{};
  final Map<int, GameAnimationEffect> _sprintEffects =
      <int, GameAnimationEffect>{};
  late OrderSystem orders;
  late Scoring scoring;
  late FireHazard fire;

  double elapsed = 0;
  bool finished = false;

  /// Bridge to the Flutter HUD overlay.
  final ValueNotifier<HudState> hud = ValueNotifier(HudState.empty());

  String _message = '';
  double _messageUntil = 0;

  Set<LogicalKeyboardKey> _keyboardKeys = <LogicalKeyboardKey>{};
  final Set<LogicalKeyboardKey> _touchKeys = <LogicalKeyboardKey>{};
  Set<LogicalKeyboardKey> _keys = <LogicalKeyboardKey>{};
  Set<LogicalKeyboardKey> _prevKeys = <LogicalKeyboardKey>{};
  final Set<LogicalKeyboardKey> _keyDownEvents = <LogicalKeyboardKey>{};
  final Map<int, int> _interactionTargets = <int, int>{};

  /// Analog direction from the mobile joystick (player 1 only). Magnitude is
  /// 0..1 and already dead-zoned by the widget.
  final Vector2 _joystick = Vector2.zero();
  bool _joystickActive = false;

  /// Invisible marker the camera follows (midpoint of every player).
  final PositionComponent _cameraTarget = PositionComponent();
  bool _gridReady = false;

  /// Press order of each key, used to disambiguate facing when the character is
  /// moving diagonally (most recently pressed direction wins).
  final Map<LogicalKeyboardKey, int> _keyDownOrder =
      <LogicalKeyboardKey, int>{};
  int _keySeq = 0;

  double get timeLeft => (level.duration - elapsed).clamp(0.0, 1e9);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    manifest = await AssetManifest.load();
    levelData = LevelLoader.load(level);
    grid = levelData.grid;
    stations.addAll(levelData.stations);
    _gridReady = true;

    scoring = Scoring();
    orders = OrderSystem();
    fire = FireHazard();
    world.add(orders);
    world.add(fire);

    world.add(KitchenRenderer());
    world.add(FireRenderer());

    final p1 = Player(
      playerIndex: 0,
      controls: ControlScheme.p1,
      characterId: 'cat',
    );
    await world.add(p1);
    p1.position = _spawnPixel(levelData.p1Spawn);
    players.add(p1);

    if (playerCount >= 2) {
      final p2 = Player(
        playerIndex: 1,
        controls: ControlScheme.p2,
        characterId: 'dog',
      );
      await world.add(p2);
      p2.position = _spawnPixel(levelData.p2Spawn);
      players.add(p2);
    }

    world.add(_cameraTarget);
    _setupCamera();
  }

  // ---------------------------------------------------------------
  // Camera (full-screen cover view that follows the players)
  // ---------------------------------------------------------------

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _applyCameraZoom();
    _clampCamera();
  }

  /// Zooms so the level always fills the screen (no letterbox bars) and the
  /// camera has room to move.
  void _applyCameraZoom() {
    if (!_gridReady || size.x <= 0 || size.y <= 0) return;
    final worldWidth = grid.cols * Grid.tileSize.toDouble();
    final worldHeight = grid.rows * Grid.tileSize.toDouble();
    camera.viewfinder.zoom = max(size.x / worldWidth, size.y / worldHeight);
  }

  void _setupCamera() {
    camera.viewfinder.anchor = Anchor.center;
    _applyCameraZoom();
    _cameraTarget.position = _playersCenter();
    camera.follow(_cameraTarget, maxSpeed: 560, snap: true);
    _clampCamera();
  }

  Vector2 _playersCenter() {
    if (players.isEmpty) return Vector2.zero();
    final center = Vector2.zero();
    for (final p in players) {
      center.add(p.position);
    }
    return center / players.length.toDouble();
  }

  /// Keeps the viewport inside the level bounds, centring the axis when the
  /// whole level is already visible on it.
  void _clampCamera() {
    if (!_gridReady) return;
    final worldWidth = grid.cols * Grid.tileSize.toDouble();
    final worldHeight = grid.rows * Grid.tileSize.toDouble();
    final view = camera.viewport.size;
    final zoom = camera.viewfinder.zoom;
    if (view.x <= 0 || view.y <= 0 || zoom <= 0) return;

    final halfWidth = view.x / (2 * zoom);
    final halfHeight = view.y / (2 * zoom);
    final target = _cameraTarget.position;
    final x = halfWidth * 2 >= worldWidth
        ? worldWidth / 2
        : target.x.clamp(halfWidth, worldWidth - halfWidth).toDouble();
    final y = halfHeight * 2 >= worldHeight
        ? worldHeight / 2
        : target.y.clamp(halfHeight, worldHeight - halfHeight).toDouble();
    camera.viewfinder.position = Vector2(x, y);
  }

  Vector2 _spawnPixel(List<int> tile) =>
      grid.tileCenter(tile[0], tile[1]) + Vector2(worldOffsetX, worldOffsetY);

  // ---------------------------------------------------------------
  // Input
  // ---------------------------------------------------------------

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    _keyboardKeys = Set<LogicalKeyboardKey>.of(keysPressed);
    _syncInputKeys();
    if (event is KeyDownEvent) {
      _keyDownEvents.add(event.logicalKey);
      _keyDownOrder[event.logicalKey] = _keySeq++;
    }
    return KeyEventResult.handled;
  }

  /// Updates a virtual key from the mobile touch controls.
  void setTouchKey(LogicalKeyboardKey key, bool pressed) {
    if (pressed) {
      if (_touchKeys.add(key)) {
        _keyDownEvents.add(key);
        _keyDownOrder[key] = _keySeq++;
      }
    } else {
      _touchKeys.remove(key);
    }
    _syncInputKeys();
  }

  /// Releases any virtual keys when the touch overlay is disposed.
  void clearTouchKeys() {
    _touchKeys.clear();
    _syncInputKeys();
  }

  /// Analog movement from the mobile joystick. [direction] is normalised
  /// (length 0..1) and already dead-zoned by the widget.
  void setJoystick(Vector2 direction) {
    _joystick.setFrom(direction);
    _joystickActive = _joystick.length2 > 1e-4;
  }

  /// Recentres the joystick when the touch overlay is disposed.
  void clearJoystick() {
    _joystick.setZero();
    _joystickActive = false;
  }

  void _syncInputKeys() {
    _keys = <LogicalKeyboardKey>{..._keyboardKeys, ..._touchKeys};
  }

  bool _justPressed(LogicalKeyboardKey k) =>
      _keyDownEvents.contains(k) ||
      (_keys.contains(k) && !_prevKeys.contains(k));

  // ---------------------------------------------------------------
  // Update loop
  // ---------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    if (finished) return;

    elapsed += dt;
    scoring.update(dt);

    _desiredStationEffects.clear();
    for (final p in players) {
      _updatePlayerMovement(p, dt);
      final holdConsumed = _updateHoldInteraction(p, dt);
      _pickupFloorItem(p);

      final shouldInteract = _shouldInteract(p);
      if (!holdConsumed && shouldInteract) _onInteract(p);
      if (_justPressed(p.controls.throwKey)) _onThrow(p);
    }
    _syncStationEffects();
    _prevKeys = Set<LogicalKeyboardKey>.of(_keys);
    _keyDownEvents.clear();

    _updateStoves(dt);

    if (elapsed >= level.duration) {
      _finish();
    }
    _cameraTarget.position.setFrom(_playersCenter());
    _clampCamera();
    _pushHud();
  }

  void _finish() {
    finished = true;
    final stars = level.starsFor(scoring.score);
    onFinished(GameResult(level: level, score: scoring.score, stars: stars));
  }

  void showMessage(String msg, [double seconds = 2.0]) {
    _message = msg;
    _messageUntil = elapsed + seconds;
  }

  bool _shouldInteract(Player p) {
    final key = p.controls.interact;
    final justPressed = _justPressed(key);
    if (!_keys.contains(key) && !justPressed) {
      _interactionTargets.remove(p.playerIndex);
      return false;
    }

    final tile = p.facingTile;
    if (levelData.stationAt(tile[0], tile[1]) == null) {
      _interactionTargets.remove(p.playerIndex);
      return false;
    }

    final target = grid.index(tile[0], tile[1]);
    if (justPressed || _interactionTargets[p.playerIndex] != target) {
      _interactionTargets[p.playerIndex] = target;
      return true;
    }
    return false;
  }

  // ---------------------------------------------------------------
  // Movement (GDD 4.1): continuous position + grid collision,
  // axis-separated so the player slides along blocked edges.
  // ---------------------------------------------------------------

  void _updatePlayerMovement(Player p, double dt) {
    final c = p.controls;
    var dx = 0.0;
    var dy = 0.0;
    var joystickDriven = false;

    // The virtual joystick drives player 1 with analog magnitude; the keyboard
    // stays available and takes over when the stick is released.
    if (p.playerIndex == 0 && _joystickActive) {
      dx = _joystick.x;
      dy = _joystick.y;
      joystickDriven = true;
    } else {
      if (_keys.contains(c.left)) dx -= 1;
      if (_keys.contains(c.right)) dx += 1;
      if (_keys.contains(c.up)) dy -= 1;
      if (_keys.contains(c.down)) dy += 1;
    }

    p.moving = dx != 0 || dy != 0;
    // Pushing the stick all the way to the rim sprints, matching the DASH key.
    final sprintHeld = _keys.contains(c.sprintKey) ||
        (joystickDriven && _joystick.length > 0.92);
    p.sprinting = p.moving && sprintHeld;
    if (!p.moving) {
      _syncSprintEffect(p);
      return;
    }

    // Diagonal movement is allowed, but facing is snapped to a cardinal
    // direction so interaction / throwing never target an ambiguous tile.
    p.facing = _resolveFacing(p, dx, dy, joystickDriven);

    final len = sqrt(dx * dx + dy * dy);
    dx /= len;
    dy /= len;

    final analog = joystickDriven ? _joystick.length.clamp(0.0, 1.0) : 1.0;
    final step =
        (p.sprinting ? Player.sprintSpeed : Player.speed) * analog * dt;
    // X axis, then Y axis: blocked axes slide along the obstacle.
    final nx = p.position.x + dx * step;
    if (isBoxFree(nx, p.position.y)) p.position.x = nx;
    final ny = p.position.y + dy * step;
    if (isBoxFree(p.position.x, ny)) p.position.y = ny;
    _syncSprintEffect(p);
  }

  void _syncSprintEffect(Player p) {
    final current = _sprintEffects[p.playerIndex];
    if (!p.sprinting) {
      current?.removeFromParent();
      _sprintEffects.remove(p.playerIndex);
      return;
    }

    final animation = manifest.effects['sprint_wind']?.animation;
    if (animation == null) return;
    final angle = _sprintWindAngle(p.facingCardinal);
    if (current == null) {
      final effect = GameAnimationEffect(
        effectId: 'sprint_wind',
        animation: animation,
        position: p.position.clone(),
        effectPriority: 8,
        angle: angle,
      );
      _sprintEffects[p.playerIndex] = effect;
      world.add(effect);
    } else {
      current.position.setFrom(p.position);
      current.angle = angle;
    }
  }

  double _sprintWindAngle(Vector2 facing) {
    if (facing.x != 0) return facing.x > 0 ? 0 : pi;
    return facing.y > 0 ? -pi / 2 : pi / 2;
  }

  /// Cardinal facing for the current input. With a keyboard, when two
  /// directions are held the most recently pressed one wins. With the analog
  /// stick the dominant axis wins. Either way [Player.facingTile] points at the
  /// tile the character is actually looking at.
  Vector2 _resolveFacing(Player p, double dx, double dy, bool joystickDriven) {
    final c = p.controls;
    if (dx != 0 && dy != 0) {
      if (joystickDriven) {
        return dx.abs() >= dy.abs() ? Vector2(dx.sign, 0) : Vector2(0, dy.sign);
      }
      final horizontal = dx < 0 ? c.left : c.right;
      final vertical = dy < 0 ? c.up : c.down;
      final hOrder = _keyDownOrder[horizontal] ?? -1;
      final vOrder = _keyDownOrder[vertical] ?? -1;
      if (hOrder >= vOrder) return Vector2(dx.sign, 0);
      return Vector2(0, dy.sign);
    }
    if (dx != 0) return Vector2(dx.sign, 0);
    return Vector2(0, dy.sign);
  }

  bool isBoxFree(double cx, double cy) {
    const r = Player.hitRadius;
    const corners = [
      [-r, -r],
      [r, -r],
      [-r, r],
      [r, r],
    ];
    for (final o in corners) {
      if (!isPixelFree(cx + o[0], cy + o[1])) return false;
    }
    return true;
  }

  /// True if a pixel (game coordinates) lies on a walkable, non-burning tile.
  bool isPixelFree(double px, double py) {
    final gx = ((px - worldOffsetX) / Grid.tileSize).floor();
    final gy = ((py - worldOffsetY) / Grid.tileSize).floor();
    if (!grid.walkable(gx, gy)) return false;
    if (fire.isBurning(gx, gy)) return false;
    return true;
  }

  // ---------------------------------------------------------------
  // Interactions (GDD 4.2)
  // ---------------------------------------------------------------

  void _onInteract(Player p) {
    final t = p.facingTile;
    final st = levelData.stationAt(t[0], t[1]);
    if (st == null) return;

    switch (st.type) {
      case TileType.crateTomato:
        p.held ??= Item.ingredient(ItemKind.tomatoRaw);
        break;
      case TileType.cratePatty:
        p.held ??= Item.ingredient(ItemKind.pattyRaw);
        break;
      case TileType.crateBun:
        p.held ??= Item.ingredient(ItemKind.bun);
        break;
      case TileType.dishCrateRamen:
        p.held ??= Item.ingredient(ItemKind.ramen);
        break;
      case TileType.dishCrateSushi:
        p.held ??= Item.ingredient(ItemKind.sushi);
        break;
      case TileType.dishCratePizza:
        p.held ??= Item.ingredient(ItemKind.pizza);
        break;
      case TileType.plateStack:
      case TileType.dishRack:
        p.held ??= Item.plate();
        break;
      case TileType.trashBin:
        _useTrash(p);
        break;
      case TileType.servingWindow:
      case TileType.servingCloche:
        _serve(p);
        break;
      case TileType.counter:
      case TileType.platingCounter:
      case TileType.sauceTray:
      case TileType.cuttingBoard:
      case TileType.stove:
      case TileType.sink:
        _useStorageStation(p, st);
        break;
      default:
        break;
    }
  }

  void _useTrash(Player p) {
    final h = p.held;
    if (h == null) return;
    if (h.isPlate) {
      h.plateContents.clear();
      h.dirty = false; // scraped clean
    } else {
      p.held = null;
    }
  }

  void _serve(Player p) {
    final h = p.held;
    if (h == null) {
      showMessage('Hold a plated dish to serve');
      return;
    }
    if (!h.isPlate) {
      showMessage('Plate the food first!');
      return;
    }
    if (h.dirty) {
      showMessage('Wash that plate first!');
      return;
    }
    if (h.plateContents.isEmpty) {
      showMessage('Add food to the plate!');
      return;
    }
    final result = orders.serve(h.plateContents);
    final base = result.order?.recipe.baseScore ?? 0;
    final points = scoring.applyServe(result, base);
    switch (result.grade) {
      case ServeGrade.perfect:
        showMessage('PERFECT! +$points');
        break;
      case ServeGrade.partial:
        showMessage('Partial +$points');
        break;
      case ServeGrade.wrong:
        showMessage('Wrong dish! $points');
        break;
    }
    // The plate comes back dirty and must be washed at the sink.
    h.plateContents.clear();
    h.dirty = true;
  }

  void _useStorageStation(Player p, Station st) {
    final heldItem = p.held;
    final onStation = st.item;

    // Pick up.
    if (heldItem == null && onStation != null) {
      if (st.type == TileType.stove) {
        st.cooking = false;
        st.progress = 0;
      }
      p.held = onStation;
      st.item = null;
      return;
    }

    // Place.
    if (heldItem != null && onStation == null && st.canHoldItem) {
      if (st.type == TileType.stove) {
        // Only raw patties go on the stove.
        if (heldItem.isPlate || heldItem.kind != ItemKind.pattyRaw) return;
        st.item = heldItem;
        st.cooking = true;
        st.progress = 0;
        p.held = null;
        return;
      }
      if (st.type == TileType.sink) {
        // Sink only accepts dirty plates (washing station).
        if (!heldItem.isPlate || !heldItem.dirty) return;
        st.item = heldItem;
        st.progress = 0;
        p.held = null;
        return;
      }
      st.item = heldItem;
      st.progress = 0;
      p.held = null;
      return;
    }

    // Combine with a plate (either direction).
    if (heldItem != null && onStation != null) {
      _tryCombine(p, st);
    }
  }

  bool _tryCombine(Player p, Station st) {
    final heldItem = p.held;
    final onStation = st.item;
    if (heldItem == null || onStation == null) return false;

    final plate =
        heldItem.isPlate ? heldItem : (onStation.isPlate ? onStation : null);
    final food = heldItem.isPlate ? onStation : heldItem;
    if (plate == null ||
        plate.dirty ||
        food.isPlate ||
        plate.plateContents.length >= 3 ||
        !isPlatable(food.kind!)) {
      return false;
    }

    plate.plateContents.add(food.kind!);
    if (food == onStation) {
      st.item = null;
      st.progress = 0;
    } else {
      p.held = null;
    }
    return true;
  }

  /// Held-key interactions: chopping (1.2 s), washing (1 s), fire (1 s).
  bool _updateHoldInteraction(Player p, double dt) {
    if (!_keys.contains(p.controls.interact)) return false;
    final t = p.facingTile;

    // Fire extinguishing.
    if (fire.isBurning(t[0], t[1])) {
      final idx = grid.index(t[0], t[1]);
      if (fire.extinguishAt(idx, dt)) {
        showMessage('Fire out!');
      }
      return true;
    }

    final st = levelData.stationAt(t[0], t[1]);
    if (st == null || st.item == null) return false;

    if (st.type == TileType.cuttingBoard &&
        st.item!.kind == ItemKind.tomatoRaw) {
      _markStationEffect(st, 'knife_cutting');
      st.progress += dt / 1.2;
      if (st.progress >= 1) {
        st.item = Item.ingredient(ItemKind.tomatoChopped);
        st.progress = 0;
      }
      return true;
    } else if (st.type == TileType.sink && st.item!.isPlate && st.item!.dirty) {
      _markStationEffect(st, 'wash_bubbles');
      st.progress += dt / 1.0;
      if (st.progress >= 1) {
        st.item!.dirty = false;
        st.progress = 0;
        showMessage('Plate washed');
      }
      return true;
    } else if (!_justPressed(p.controls.interact)) {
      return _tryCombine(p, st);
    }
    return false;
  }

  void _markStationEffect(Station st, String effectId) {
    _desiredStationEffects[grid.index(st.gx, st.gy)] = effectId;
  }

  void _syncStationEffects() {
    final keys = <int>{
      ..._stationEffects.keys,
      ..._desiredStationEffects.keys,
    };
    for (final idx in keys) {
      final desired = _desiredStationEffects[idx];
      var current = _stationEffects[idx];
      if (current != null && current.effectId != desired) {
        current.removeFromParent();
        _stationEffects.remove(idx);
        current = null;
      }
      if (desired == null || current != null) continue;

      final animation = manifest.effects[desired]?.animation;
      if (animation == null) continue;
      final st = stations.firstWhere(
          (candidate) => grid.index(candidate.gx, candidate.gy) == idx);
      final effect = GameAnimationEffect(
        effectId: desired,
        animation: animation,
        position: Vector2(
          worldOffsetX + st.gx * Grid.tileSize + Grid.tileSize / 2,
          worldOffsetY + st.gy * Grid.tileSize + Grid.tileSize / 2,
        ),
        mirrorX: desired == 'knife_cutting',
        effectPriority: 1,
      );
      _stationEffects[idx] = effect;
      world.add(effect);
    }
  }

  // ---------------------------------------------------------------
  // Stoves (GDD 4.4): cooking 0-8s, done window 8-14s, burnt at 18s.
  // ---------------------------------------------------------------

  static const double cookDoneAt = 8.0;
  static const double cookWindowEnd = 14.0;
  static const double cookBurntAt = 18.0;

  void _updateStoves(double dt) {
    for (final st in stations) {
      if (st.type != TileType.stove || !st.cooking || st.item == null) {
        continue;
      }
      st.progress += dt;
      if (st.progress >= cookBurntAt) {
        st.item = Item.ingredient(ItemKind.pattyBurnt);
        st.cooking = false;
        showMessage('Burnt!');
      } else if (st.progress >= cookDoneAt &&
          st.item!.kind == ItemKind.pattyRaw) {
        st.item = Item.ingredient(ItemKind.pattyCooked);
      }
    }
  }

  // ---------------------------------------------------------------
  // Throwing (GDD 4.9)
  // ---------------------------------------------------------------

  void _onThrow(Player p) {
    final h = p.held;
    if (h == null) return;
    final dir = p.facingCardinal;
    if (dir.x == 0 && dir.y == 0) return;
    p.held = null;
    world.add(ThrownItem(
      item: h,
      start: p.position.clone(),
      direction: dir,
    ));
  }

  void landThrownItem(ThrownItem t) {
    t.removeFromParent();
    final gx = ((t.position.x - worldOffsetX) / Grid.tileSize).floor();
    final gy = ((t.position.y - worldOffsetY) / Grid.tileSize).floor();
    final st = levelData.stationAt(gx, gy);
    if (st != null &&
        st.canHoldItem &&
        st.item == null &&
        st.type != TileType.stove &&
        st.type != TileType.sink) {
      st.item = t.item;
      st.progress = 0;
      return;
    }
    if (grid.walkable(gx, gy)) {
      floorItems.add(FloorItem(gx, gy, t.item));
    }
    // Item landing on a wall is lost (rare edge case).
  }

  void _pickupFloorItem(Player p) {
    if (p.held != null) return;
    final g = p.gridPos;
    for (var i = 0; i < floorItems.length; i++) {
      final f = floorItems[i];
      if (f.gx == g[0] && f.gy == g[1]) {
        p.held = f.item;
        floorItems.removeAt(i);
        return;
      }
    }
  }

  // ---------------------------------------------------------------
  // HUD bridge
  // ---------------------------------------------------------------

  void _pushHud() {
    hud.value = HudState(
      score: scoring.score,
      combo: scoring.combo,
      multiplier: scoring.multiplier,
      timeLeft: timeLeft,
      duration: level.duration,
      orders: orders.active
          .map((o) => OrderView(
                label: o.recipe.label,
                icons: ['plate_empty', ...o.recipe.iconNames],
                fraction: o.fraction,
              ))
          .toList(growable: false),
      message: elapsed < _messageUntil ? _message : '',
      levelName: level.name,
    );
  }
}

/// Draws the grid, stations, items on stations, floor items and progress
/// indicators. Players / fire / thrown items render above this.
class KitchenRenderer extends PositionComponent
    with HasGameReference<ChaosKitchenGame> {
  KitchenRenderer();

  static final Paint _barBg = Paint()..color = const Color(0x99000000);
  static final Paint _barFg = Paint()..color = const Color(0xFF66BB6A);
  static final Paint _ringPaint = Paint()
    ..color = const Color(0xFFFFEE58)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  static const Map<TileType, String> _tileSprites = {
    TileType.floorA: 'floor_a',
    TileType.floorB: 'floor_b',
    TileType.wall: 'wall',
    TileType.counter: 'counter',
    TileType.cuttingBoard: 'cutting_board',
    TileType.stove: 'stove',
    TileType.sink: 'sink',
    TileType.crateTomato: 'crate_tomato',
    TileType.cratePatty: 'crate_patty',
    TileType.crateBun: 'crate_bun',
    TileType.plateStack: 'plate_stack',
    TileType.servingWindow: 'serving_window',
    TileType.trashBin: 'trash_bin',
    TileType.dishCrateRamen: 'dish_crate_ramen',
    TileType.dishCrateSushi: 'dish_crate_sushi',
    TileType.dishCratePizza: 'dish_crate_pizza',
    TileType.dishRack: 'dish_rack',
    TileType.platingCounter: 'plating_counter',
    TileType.servingCloche: 'serving_cloche',
    TileType.sauceTray: 'sauce_tray',
  };

  static const Map<TileType, Color> _tileFallback = {
    TileType.floorA: Color(0xFF8D6E63),
    TileType.floorB: Color(0xFF7B5E57),
    TileType.wall: Color(0xFF37474F),
    TileType.counter: Color(0xFF9E9E9E),
    TileType.cuttingBoard: Color(0xFFBCAAA4),
    TileType.stove: Color(0xFF546E7A),
    TileType.sink: Color(0xFF4FC3F7),
    TileType.crateTomato: Color(0xFFE57373),
    TileType.cratePatty: Color(0xFFA1887F),
    TileType.crateBun: Color(0xFFFFD54F),
    TileType.plateStack: Color(0xFFECEFF1),
    TileType.servingWindow: Color(0xFF81C784),
    TileType.trashBin: Color(0xFF616161),
    TileType.dishCrateRamen: Color(0xFFB87333),
    TileType.dishCrateSushi: Color(0xFFB87333),
    TileType.dishCratePizza: Color(0xFFB87333),
    TileType.dishRack: Color(0xFF90A4AE),
    TileType.platingCounter: Color(0xFF9E6A45),
    TileType.servingCloche: Color(0xFFE8C98D),
    TileType.sauceTray: Color(0xFF8A5A3D),
  };

  @override
  int get priority => -10;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final game = this.game;
    final grid = game.grid;
    final sheet = game.manifest.tilesFor(game.level.tileset);
    const ts = Grid.tileSize;

    // Tiles.
    for (var y = 0; y < grid.rows; y++) {
      for (var x = 0; x < grid.cols; x++) {
        final t = grid.at(x, y);
        final rect = Rect.fromLTWH(
          ChaosKitchenGame.worldOffsetX + x * ts.toDouble(),
          ChaosKitchenGame.worldOffsetY + y * ts.toDouble(),
          ts.toDouble(),
          ts.toDouble(),
        );
        final name = _tileSprites[t]!;
        if (sheet.image != null && sheet.has(name)) {
          sheet.sprite(name).renderRect(canvas, rect);
        } else {
          canvas.drawRect(rect, Paint()..color = _tileFallback[t]!);
        }
      }
    }

    // Station contents + progress.
    final items = game.manifest.items;
    for (final st in game.stations) {
      final baseX = ChaosKitchenGame.worldOffsetX + st.gx * ts.toDouble();
      final baseY = ChaosKitchenGame.worldOffsetY + st.gy * ts.toDouble();
      final it = st.item;
      if (it != null) {
        final dst = Rect.fromLTWH(baseX + 4, baseY + 4, ts - 8.0, ts - 8.0);
        if (items.image != null) {
          items.sprite(it.spriteName).renderRect(canvas, dst);
        } else {
          canvas.drawRect(dst, Paint()..color = const Color(0xFFFFF176));
        }
      }
      // Chop / wash progress bar.
      if ((st.type == TileType.cuttingBoard || st.type == TileType.sink) &&
          st.progress > 0) {
        final frac = st.progress.clamp(0.0, 1.0);
        canvas.drawRect(
          Rect.fromLTWH(baseX + 2, baseY - 5, ts - 4.0, 4),
          _barBg,
        );
        canvas.drawRect(
          Rect.fromLTWH(baseX + 2, baseY - 5, (ts - 4.0) * frac, 4),
          _barFg,
        );
      }
      // Stove progress ring (green -> yellow -> red by phase).
      if (st.type == TileType.stove && st.cooking) {
        final frac =
            (st.progress / ChaosKitchenGame.cookBurntAt).clamp(0.0, 1.0);
        final color = st.progress < ChaosKitchenGame.cookDoneAt
            ? const Color(0xFF66BB6A)
            : (st.progress < ChaosKitchenGame.cookWindowEnd
                ? const Color(0xFFFFEE58)
                : const Color(0xFFEF5350));
        canvas.drawArc(
          Rect.fromLTWH(baseX + 3, baseY + 3, ts - 6.0, ts - 6.0),
          -pi / 2,
          2 * pi * frac,
          false,
          _ringPaint..color = color,
        );
      }
    }

    // Floor items.
    for (final f in game.floorItems) {
      final dst = Rect.fromLTWH(
        ChaosKitchenGame.worldOffsetX + (f.gx * ts).toDouble() + 6.0,
        ChaosKitchenGame.worldOffsetY + (f.gy * ts).toDouble() + 6.0,
        ts - 12.0,
        ts - 12.0,
      );
      if (items.image != null) {
        items.sprite(f.item.spriteName).renderRect(canvas, dst);
      } else {
        canvas.drawRect(dst, Paint()..color = const Color(0xFFFFCC80));
      }
    }
  }
}
