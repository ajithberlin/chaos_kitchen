import 'dart:async';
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
import '../net/net_config.dart';
import '../net/network_bridge.dart';
import '../net/protocol.dart';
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
import 'systems/audio_manager.dart';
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
    AudioManager? audioManager,
    this.network,
    this.roster = const <LobbyPlayer>[],
    this.localPlayerId = 0,
  }) : audioManager = audioManager ?? AudioManager.instance;

  final LevelDef level;
  final int playerCount;
  final void Function(GameResult result) onFinished;
  final AudioManager audioManager;

  /// Non-null in multiplayer: host or client bridge to the room.
  final NetworkBridge? network;

  /// Lobby roster for a networked match (empty in local play).
  final List<LobbyPlayer> roster;

  /// Lobby id of the player this device drives.
  final int localPlayerId;

  bool get isNetworked => network != null && roster.isNotEmpty;
  bool get isClient => isNetworked && !network!.isHost;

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
  final Map<int, GameAnimationEffect> _sprintWindEffects =
      <int, GameAnimationEffect>{};
  final Map<int, GameAnimationEffect> _sprintDirtEffects =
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

  // --- Multiplayer ---
  final Map<int, Station> _stationByIndex = <int, Station>{};
  List<OrderSnapshot> _netOrders = const <OrderSnapshot>[];
  double _snapshotTimer = 0;
  double _inputSendTimer = 0;

  /// Slot index the mobile joystick drives (first local player).
  int _localTouchPlayerIndex = 0;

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

    _buildStationIndex();
    await _spawnPlayers();

    world.add(_cameraTarget);
    _setupCamera();

    unawaited(audioManager.playBgm(AudioManager.bgmLevel));
  }

  @override
  void onRemove() {
    unawaited(audioManager.stopBgm());
    super.onRemove();
  }

  void _buildStationIndex() {
    _stationByIndex.clear();
    for (final st in stations) {
      _stationByIndex[grid.index(st.gx, st.gy)] = st;
    }
  }

  /// Spawns 1-2 local players, or every player in the networked roster.
  Future<void> _spawnPlayers() async {
    if (isNetworked) {
      final spawns = _computeSpawns(roster.length);
      var localAssigned = false;
      for (var i = 0; i < roster.length; i++) {
        final lp = roster[i];
        final isLocal = lp.id == localPlayerId;
        final p = Player(
          playerIndex: i,
          playerId: lp.id,
          isLocal: isLocal,
          controls: ControlScheme.p1,
          characterId: lp.character,
        );
        await world.add(p);
        p.position = _spawnPixel(spawns[i]);
        players.add(p);
        if (isLocal && !localAssigned) {
          _localTouchPlayerIndex = i;
          localAssigned = true;
        }
      }
      return;
    }

    final spawns = _computeSpawns(playerCount);
    for (var i = 0; i < playerCount; i++) {
      final p = Player(
        playerIndex: i,
        controls: i == 0 ? ControlScheme.p1 : ControlScheme.p2,
        characterId: i == 0 ? 'cat' : 'dog',
      );
      await world.add(p);
      p.position = _spawnPixel(spawns[i]);
      players.add(p);
    }
    _localTouchPlayerIndex = 0;
  }

  /// Picks up to [count] well-spread walkable spawn tiles. The first two reuse
  /// the level's designed spawns; the rest are greedily chosen to maximise
  /// distance from the already-chosen tiles.
  List<List<int>> _computeSpawns(int count) {
    final seeds = <List<int>>[levelData.p1Spawn, levelData.p2Spawn];
    final spawns = <List<int>>[];
    for (var i = 0; i < count; i++) {
      if (i < seeds.length) {
        spawns.add(seeds[i]);
      } else {
        spawns.add(_farthestWalkable(spawns));
      }
    }
    return spawns;
  }

  List<int> _farthestWalkable(List<List<int>> chosen) {
    List<int>? best;
    var bestDist = -1.0;
    for (var y = 0; y < grid.rows; y++) {
      for (var x = 0; x < grid.cols; x++) {
        if (!grid.walkable(x, y)) continue;
        if (levelData.stationAt(x, y) != null) continue;
        var minDist = double.infinity;
        for (final c in chosen) {
          final d =
              ((x - c[0]) * (x - c[0]) + (y - c[1]) * (y - c[1])).toDouble();
          if (d < minDist) minDist = d;
        }
        if (minDist > bestDist) {
          bestDist = minDist;
          best = [x, y];
        }
      }
    }
    return best ?? levelData.p1Spawn;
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

    if (isClient) {
      _updateClient(dt);
      return;
    }

    elapsed += dt;
    scoring.update(dt);

    _desiredStationEffects.clear();
    for (final p in players) {
      final frame = _frameFor(p);
      _updatePlayerMovement(p, dt, frame);
      final holdConsumed = _updateHoldInteraction(p, dt, frame);
      _pickupFloorItem(p);

      final shouldInteract = _shouldInteract(p, frame);
      if (!holdConsumed && shouldInteract) _onInteract(p);
      if (frame.throwPressed) _onThrow(p);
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
    _publishSnapshotIfHost(dt);
    _pushHud();
  }

  // ---------------------------------------------------------------
  // Multiplayer: input frames + snapshots
  // ---------------------------------------------------------------

  /// Client loop: stream local input up, render the host's latest snapshot.
  void _updateClient(double dt) {
    final bridge = network!;
    final local = _localPlayer();
    if (local != null) {
      final frame = _buildLocalFrame(local);
      _inputSendTimer += dt;
      if (_inputSendTimer >= 1 / 30) {
        _inputSendTimer = 0;
        bridge.sendLocalInput(frame);
      }
    }
    // Edge-detect locally too so one-shot presses do not repeat every frame.
    _prevKeys = Set<LogicalKeyboardKey>.of(_keys);
    _keyDownEvents.clear();

    final snapshot = bridge.latestSnapshot();
    if (snapshot != null) _applySnapshot(snapshot);
    for (final p in players) {
      _syncSprintEffect(p);
    }
    _cameraTarget.position.setFrom(_playersCenter());
    _clampCamera();
    _pushHud();
  }

  Player? _localPlayer() {
    for (final p in players) {
      if (p.isLocal) return p;
    }
    return null;
  }

  Player? _playerById(int id) {
    for (final p in players) {
      if (p.playerId == id) return p;
    }
    return null;
  }

  InputFrame _frameFor(Player p) {
    if (p.isLocal) return _buildLocalFrame(p);
    return network?.remoteInput(p.playerId) ?? InputFrame.idle();
  }

  /// Turns this device's keyboard / joystick into one input frame.
  InputFrame _buildLocalFrame(Player p) {
    final c = p.controls;
    var dx = 0.0;
    var dy = 0.0;
    var joystickDriven = false;

    if (p.playerIndex == _localTouchPlayerIndex && _joystickActive) {
      dx = _joystick.x;
      dy = _joystick.y;
      joystickDriven = true;
    } else {
      if (_keys.contains(c.left)) dx -= 1;
      if (_keys.contains(c.right)) dx += 1;
      if (_keys.contains(c.up)) dy -= 1;
      if (_keys.contains(c.down)) dy += 1;
    }

    final frame = InputFrame(
      moveX: dx,
      moveY: dy,
      analog: joystickDriven ? _joystick.length.clamp(0.0, 1.0) : 1,
      sprint: _keys.contains(c.sprintKey) ||
          (joystickDriven && _joystick.length > 0.92),
      interactHeld: _keys.contains(c.interact),
      interactPressed: _justPressed(c.interact),
      throwPressed: _justPressed(c.throwKey),
    );

    if (dx != 0 && dy != 0) {
      if (joystickDriven) {
        frame.dominantAxis = dx.abs() >= dy.abs() ? 0 : 1;
      } else {
        final horizontal = dx < 0 ? c.left : c.right;
        final vertical = dy < 0 ? c.up : c.down;
        frame.dominantAxis =
            (_keyDownOrder[horizontal] ?? -1) >= (_keyDownOrder[vertical] ?? -1)
                ? 0
                : 1;
      }
    }
    return frame;
  }

  void _publishSnapshotIfHost(double dt) {
    final bridge = network;
    if (bridge == null || !bridge.isHost) return;
    _snapshotTimer += dt;
    if (_snapshotTimer < 1 / kSnapshotHz) return;
    _snapshotTimer = 0;
    bridge.publishSnapshot(_buildSnapshot());
  }

  GameSnapshot _buildSnapshot() {
    return GameSnapshot(
      elapsed: elapsed,
      score: scoring.score,
      combo: scoring.combo,
      multiplier: scoring.multiplier,
      message: elapsed < _messageUntil ? _message : '',
      players: [
        for (final p in players)
          PlayerSnapshot(
            id: p.playerId,
            x: p.position.x,
            y: p.position.y,
            facingX: p.facingCardinal.x,
            facingY: p.facingCardinal.y,
            moving: p.moving,
            sprinting: p.sprinting,
            held: p.held?.spriteName,
          ),
      ],
      stations: [
        for (final st in stations)
          if (st.item != null || st.progress > 0)
            StationSnapshot(
              index: grid.index(st.gx, st.gy),
              item: st.item?.spriteName,
              progress: st.progress,
              cooking: st.cooking,
            ),
      ],
      fireTiles: fire.burning.toList(growable: false),
      orders: [
        for (final o in orders.active)
          OrderSnapshot(
            label: o.recipe.label,
            icons: ['plate_empty', ...o.recipe.iconNames],
            fraction: o.fraction,
          ),
      ],
    );
  }

  /// Client: adopt the host's authoritative state.
  void _applySnapshot(GameSnapshot snap) {
    elapsed = snap.elapsed;
    scoring.score = snap.score;
    scoring.combo = snap.combo;
    _message = snap.message;
    _messageUntil = snap.message.isEmpty ? -1 : elapsed + 0.75;

    for (final ps in snap.players) {
      final p = _playerById(ps.id);
      if (p == null) continue;
      p.position.setValues(ps.x, ps.y);
      p.facing = Vector2(ps.facingX, ps.facingY);
      p.moving = ps.moving;
      p.sprinting = ps.sprinting;
      p.held = ps.held == null ? null : Item.fromSpriteName(ps.held!);
    }

    for (final ss in snap.stations) {
      final st = _stationByIndex[ss.index];
      if (st == null) continue;
      st.item = ss.item == null ? null : Item.fromSpriteName(ss.item!);
      st.progress = ss.progress;
      st.cooking = ss.cooking;
    }

    fire.burning
      ..clear()
      ..addAll(snap.fireTiles);

    _netOrders = snap.orders;
  }

  void _finish() {
    finished = true;
    unawaited(audioManager.stopBgm());
    AudioManager.instance.playSfx(AudioManager.sfxWin, volume: 1.0);
    final stars = level.starsFor(scoring.score);
    network?.reportFinished(score: scoring.score, stars: stars);
    onFinished(GameResult(level: level, score: scoring.score, stars: stars));
  }

  void showMessage(String msg, [double seconds = 2.0]) {
    _message = msg;
    _messageUntil = elapsed + seconds;
  }

  bool _shouldInteract(Player p, InputFrame frame) {
    final justPressed = frame.interactPressed;
    if (!frame.interactHeld && !justPressed) {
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

  void _updatePlayerMovement(Player p, double dt, InputFrame frame) {
    final dx = frame.moveX;
    final dy = frame.moveY;

    p.moving = frame.isMoving;
    p.sprinting = p.moving && frame.sprint;
    if (!p.moving) {
      _syncSprintEffect(p);
      return;
    }

    // Diagonal movement is allowed, but facing is snapped to a cardinal
    // direction so interaction / throwing never target an ambiguous tile.
    p.facing = _resolveFacing(dx, dy, frame.dominantAxis);

    final len = sqrt(dx * dx + dy * dy);
    final dirX = dx / len;
    final dirY = dy / len;

    final analog = frame.analog.clamp(0.0, 1.0);
    final step =
        (p.sprinting ? Player.sprintSpeed : Player.speed) * analog * dt;
    // X axis, then Y axis: blocked axes slide along the obstacle.
    final nx = p.position.x + dirX * step;
    if (isBoxFree(nx, p.position.y)) p.position.x = nx;
    final ny = p.position.y + dirY * step;
    if (isBoxFree(p.position.x, ny)) p.position.y = ny;
    _syncSprintEffect(p);
  }

  void _syncSprintEffect(Player p) {
    if (!p.sprinting) {
      _sprintWindEffects.remove(p.playerIndex)?.removeFromParent();
      _sprintDirtEffects.remove(p.playerIndex)?.removeFromParent();
      return;
    }

    final windAnimation = manifest.effects['sprint_wind']?.animation;
    if (windAnimation != null) {
      final current = _sprintWindEffects[p.playerIndex];
      final angle = _sprintWindAngle(p.facingCardinal);
      if (current == null) {
        final effect = GameAnimationEffect(
          effectId: 'sprint_wind',
          animation: windAnimation,
          position: p.position.clone(),
          effectPriority: 0,
          angle: angle,
        );
        _sprintWindEffects[p.playerIndex] = effect;
        world.add(effect);
      } else {
        current.position.setFrom(p.position);
        current.angle = angle;
      }
    }

    final dirtAnimation = manifest.effects['dirt_sprint']?.animation;
    if (dirtAnimation != null) {
      final current = _sprintDirtEffects[p.playerIndex];
      if (current == null) {
        final effect = GameAnimationEffect(
          effectId: 'dirt_sprint',
          animation: dirtAnimation,
          position: p.position + Vector2(0, 8),
          effectPriority: 8,
        );
        _sprintDirtEffects[p.playerIndex] = effect;
        world.add(effect);
      } else {
        current.position.setFrom(p.position);
        current.position.y += 8;
      }
    }
  }

  double _sprintWindAngle(Vector2 facing) {
    if (facing.x != 0) return facing.x > 0 ? 0 : pi;
    return facing.y > 0 ? -pi / 2 : pi / 2;
  }

  /// Cardinal facing for the current input. When moving diagonally the
  /// [dominantAxis] (0 = X, 1 = Y) decides which way the character looks, so
  /// [Player.facingTile] always points at an unambiguous tile.
  Vector2 _resolveFacing(double dx, double dy, int dominantAxis) {
    if (dx != 0 && dy != 0) {
      return dominantAxis == 1 ? Vector2(0, dy.sign) : Vector2(dx.sign, 0);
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

    final crateKind = switch (st.type) {
      TileType.crateTomato => ItemKind.tomatoRaw,
      TileType.cratePatty => ItemKind.pattyRaw,
      TileType.crateBun => ItemKind.bun,
      TileType.dishCrateRamen => ItemKind.ramen,
      TileType.dishCrateSushi => ItemKind.sushi,
      TileType.dishCratePizza => ItemKind.pizza,
      TileType.coffeeMachine => ItemKind.coffee,
      TileType.latteStation => ItemKind.latte,
      TileType.milkshakeBlender => ItemKind.milkshake,
      TileType.matchaStation => ItemKind.matchaLatte,
      _ => null,
    };
    if (crateKind != null) {
      if (p.held == null) {
        p.held = Item.ingredient(crateKind);
        AudioManager.instance.playSfx(AudioManager.sfxPickup);
      }
      return;
    }
    if (st.type == TileType.plateStack || st.type == TileType.dishRack) {
      if (p.held == null) {
        p.held = Item.plate();
        AudioManager.instance.playSfx(AudioManager.sfxPickup);
      }
      return;
    }
    switch (st.type) {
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
    AudioManager.instance.playSfx(AudioManager.sfxTrash);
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
        AudioManager.instance.playSfx(AudioManager.sfxServePerfect);
        break;
      case ServeGrade.partial:
        showMessage('Partial +$points');
        AudioManager.instance
            .playSfx(AudioManager.sfxServePerfect, volume: 0.6);
        break;
      case ServeGrade.wrong:
        showMessage('Wrong dish! $points');
        AudioManager.instance.playSfx(AudioManager.sfxServeWrong);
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
      AudioManager.instance.playSfx(AudioManager.sfxPickup);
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
        AudioManager.instance.playSfx(AudioManager.sfxPlace);
        return;
      }
      if (st.type == TileType.sink) {
        // Sink only accepts dirty plates (washing station).
        if (!heldItem.isPlate || !heldItem.dirty) return;
        st.item = heldItem;
        st.progress = 0;
        p.held = null;
        AudioManager.instance.playSfx(AudioManager.sfxPlace);
        return;
      }
      st.item = heldItem;
      st.progress = 0;
      p.held = null;
      AudioManager.instance.playSfx(AudioManager.sfxPlace);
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
    AudioManager.instance.playSfx(AudioManager.sfxPlace);
    return true;
  }

  /// Held-key interactions: chopping (1.2 s), washing (1 s), fire (1 s).
  bool _updateHoldInteraction(Player p, double dt, InputFrame frame) {
    if (!frame.interactHeld) return false;
    final t = p.facingTile;

    // Fire extinguishing.
    if (fire.isBurning(t[0], t[1])) {
      final idx = grid.index(t[0], t[1]);
      if (fire.extinguishAt(idx, dt)) {
        showMessage('Fire out!');
        AudioManager.instance.playSfx(AudioManager.sfxExtinguish);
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
        AudioManager.instance.playSfx(AudioManager.sfxChopDone);
      }
      return true;
    } else if (st.type == TileType.sink && st.item!.isPlate && st.item!.dirty) {
      _markStationEffect(st, 'wash_bubbles');
      st.progress += dt / 1.0;
      if (st.progress >= 1) {
        st.item!.dirty = false;
        st.progress = 0;
        showMessage('Plate washed');
        AudioManager.instance.playSfx(AudioManager.sfxWashDone);
      }
      return true;
    } else if (!frame.interactPressed) {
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
        AudioManager.instance.playSfx(AudioManager.sfxCookBurnt);
      } else if (st.progress >= cookDoneAt &&
          st.item!.kind == ItemKind.pattyRaw) {
        st.item = Item.ingredient(ItemKind.pattyCooked);
        AudioManager.instance.playSfx(AudioManager.sfxCookDone);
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
    AudioManager.instance.playSfx(AudioManager.sfxThrow);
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
        AudioManager.instance.playSfx(AudioManager.sfxPickup);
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
      orders: isClient
          ? _netOrders
              .map((o) => OrderView(
                    label: o.label,
                    icons: o.icons,
                    fraction: o.fraction,
                  ))
              .toList(growable: false)
          : orders.active
              .map((o) => OrderView(
                    label: o.recipe.label,
                    icons: o.recipe.iconNames,
                    fraction: o.fraction,
                    dishIcon: o.recipe.dishSpriteName,
                    reward: o.recipe.baseScore,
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
    TileType.coffeeMachine: 'coffee_machine',
    TileType.latteStation: 'latte_station',
    TileType.milkshakeBlender: 'milkshake_blender',
    TileType.matchaStation: 'matcha_station',
    TileType.register: 'register',
    TileType.menuBoard: 'menu_board',
    TileType.pastryCase: 'pastry_case',
    TileType.shelf: 'shelf',
    TileType.table: 'table',
    TileType.chair: 'chair',
    TileType.booth: 'booth',
    TileType.plant: 'plant',
    TileType.pendantLamp: 'pendant_lamp',
    TileType.fridge: 'fridge',
    TileType.oven: 'oven',
    TileType.iceBin: 'ice_bin',
    TileType.staffDoor: 'staff_door',
    TileType.cafeDoor: 'cafe_door',
    TileType.window: 'window',
    TileType.coffeeBags: 'coffee_bags',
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
    TileType.coffeeMachine: Color(0xFFD49B38),
    TileType.latteStation: Color(0xFFB6C5C5),
    TileType.milkshakeBlender: Color(0xFFE56D7D),
    TileType.matchaStation: Color(0xFF9DBA4D),
    TileType.register: Color(0xFF2E3A35),
    TileType.menuBoard: Color(0xFF234538),
    TileType.pastryCase: Color(0xFFE8C98D),
    TileType.shelf: Color(0xFF9E6A45),
    TileType.table: Color(0xFF9E6A45),
    TileType.chair: Color(0xFF3F7772),
    TileType.booth: Color(0xFF315E4D),
    TileType.plant: Color(0xFF709B64),
    TileType.pendantLamp: Color(0xFFEFC15C),
    TileType.fridge: Color(0xFFB7C1BE),
    TileType.oven: Color(0xFF4E514D),
    TileType.iceBin: Color(0xFF5E9FBD),
    TileType.staffDoor: Color(0xFF315E4D),
    TileType.cafeDoor: Color(0xFF6E4933),
    TileType.window: Color(0xFF5E9FBD),
    TileType.coffeeBags: Color(0xFF9E6A45),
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
    for (final st in game.stations) {
      final baseX = ChaosKitchenGame.worldOffsetX + st.gx * ts.toDouble();
      final baseY = ChaosKitchenGame.worldOffsetY + st.gy * ts.toDouble();
      final it = st.item;
      if (it != null) {
        final dst = Rect.fromLTWH(baseX + 4, baseY + 4, ts - 8.0, ts - 8.0);
        final items = game.manifest.itemsForSprite(it.spriteName);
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
      final items = game.manifest.itemsForSprite(f.item.spriteName);
      if (items.image != null) {
        items.sprite(f.item.spriteName).renderRect(canvas, dst);
      } else {
        canvas.drawRect(dst, Paint()..color = const Color(0xFFFFCC80));
      }
    }
  }
}
