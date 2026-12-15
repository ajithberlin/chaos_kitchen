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
import 'content_loader.dart';
import 'level/grid.dart';
import 'level/galley_gate.dart';
import 'level/serving_cart.dart';
import 'level/isometric_projection.dart';
import 'level/level_def.dart';
import 'level/level_loader.dart';
import 'registry/content_database.dart';
import 'registry/item_def.dart';
import 'registry/tile_def.dart';
import 'systems/audio_manager.dart';
import 'systems/order_system.dart';
import 'systems/scoring.dart';
import 'systems/plate_inventory.dart';
import 'systems/match_balance.dart';

part 'kitchen_renderer.dart';
part 'service_queue.dart';

/// Result passed back to Flutter when the level ends.
class GameResult {
  GameResult(
      {required this.level,
      required this.score,
      required this.stars,
      this.config,
      this.completedDishes = 0,
      this.missedOrders = 0,
      this.runId,
      this.mode = 'solo',
      this.practice = false});
  final ResolvedMatchConfig? config;
  final int completedDishes;
  final int missedOrders;
  final String? runId;
  final String mode;
  final bool practice;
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
    this.difficulty = GameDifficulty.normal,
    this.matchConfig,
    this.roster = const <LobbyPlayer>[],
    this.localPlayerId = 0,
    this.localCharacterId = 'cat',
  })  : audioManager = audioManager ?? AudioManager.instance,
        super(world: _KitchenWorld());

  final LevelDef level;
  final GameDifficulty difficulty;
  final ResolvedMatchConfig? matchConfig;
  late ResolvedMatchConfig config;
  late PlateInventory plates;
  late final String runId;
  final Set<int> _recoveredPlayers = {};
  final int playerCount;
  final void Function(GameResult result) onFinished;
  final AudioManager audioManager;

  /// Non-null in multiplayer: host or client bridge to the room.
  final NetworkBridge? network;

  /// Lobby roster for a networked match (empty in local play).
  final List<LobbyPlayer> roster;

  /// Lobby id of the player this device drives.
  final int localPlayerId;

  /// The profile's selected chef for player one in local play.
  final String localCharacterId;

  bool get isNetworked => network != null && roster.isNotEmpty;
  bool get isClient => isNetworked && !network!.isHost;

  /// Pixel offset of the grid inside the world. The HUD is a translucent
  /// Flutter overlay on top of the full-screen camera, so no strip is reserved.
  static const double worldOffsetX = 0;
  static const double worldOffsetY = 0;

  // --- State ---
  late AssetManifest manifest;
  late Grid grid;
  final carts = <ServingCart>[];
  final _belts = <Station>[];
  final gates = <int, GalleyGate>{};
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

  late final IsometricProjection projection;
  bool _gridReady = false;
  Rect? _playArea;
  bool _followChef = false;

  /// Press order of each key, used to disambiguate facing when the character is
  /// moving diagonally (most recently pressed direction wins).
  final Map<LogicalKeyboardKey, int> _keyDownOrder =
      <LogicalKeyboardKey, int>{};
  int _keySeq = 0;

  // --- Multiplayer ---
  final Map<int, Station> _stationByIndex = <int, Station>{};
  List<OrderSnapshot> _netOrders = const <OrderSnapshot>[];
  List<DeliverySnapshot> _deliveries = <DeliverySnapshot>[];
  double _snapshotTimer = 0;
  double _inputSendTimer = 0;

  /// Slot index the mobile joystick drives (first local player).
  int _localTouchPlayerIndex = 0;

  double get transportTime =>
      level.serviceStops?.travelTime(elapsed) ?? elapsed;

  double get timeLeft => (level.duration - elapsed).clamp(0.0, 1e9);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await loadGameContent();
    manifest = await AssetManifest.load(ContentDatabase.instance!);
    levelData = LevelLoader.load(level);
    grid = levelData.grid;
    projection = IsometricProjection(grid.cols, grid.rows);
    for (final gate in GalleyGate.load(level)) {
      gates[grid.index(gate.col, gate.row)] = gate;
    }
    stations.addAll(levelData.stations);
    _gridReady = true;

    config = matchConfig ??
        MatchBalanceResolver.resolve(
            level: level,
            playerCount: isNetworked ? roster.length : playerCount,
            difficulty: difficulty,
            seed: DateTime.now().microsecondsSinceEpoch & 0x7fffffff);
    runId = network?.runId ??
        '${DateTime.now().microsecondsSinceEpoch}-${config.seed}';
    plates = PlateInventory(config.initialPlates);
    scoring = Scoring(wrongPenaltyValue: config.wrongPenalty);
    orders = OrderSystem();
    fire = FireHazard();
    world.add(orders);
    world.add(fire);

    world.add(KitchenRenderer());

    _buildStationIndex();
    _belts.addAll(stations.where((s) => s.behavior is ConveyorBehavior));
    for (final mover
        in level.movers.where((m) => m.stationRef == 'rail_cart')) {
      final home = mover.path.first;
      carts.add(ServingCart(levelData.stationAt(home[0], home[1])!, mover));
    }
    await _spawnPlayers();

    _frameKitchen();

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
    final firstChef = manifest.characters.containsKey(localCharacterId)
        ? localCharacterId
        : 'cat';
    final secondChef = firstChef == 'dog' ? 'cat' : 'dog';
    for (var i = 0; i < playerCount; i++) {
      final p = Player(
        playerIndex: i,
        controls: i == 0 ? ControlScheme.p1 : ControlScheme.p2,
        characterId: i == 0 ? firstChef : secondChef,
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
  // Isometric camera
  // ---------------------------------------------------------------

  @override
  Color backgroundColor() => level.tileset == 'ferry'
      ? const Color(0xff203e50)
      : const Color(0xff292838);

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _frameKitchen();
  }

  /// The visible area between the HUD, touch controls, and safe-area insets.
  void setPlayArea(Rect area, {bool followChef = false}) {
    if (_playArea == area && _followChef == followChef) return;
    _playArea = area;
    _followChef = followChef;
    _frameKitchen();
  }

  void _frameKitchen() {
    if (!_gridReady || size.x <= 0 || size.y <= 0) return;
    final viewport = Rect.fromLTWH(0, 0, size.x, size.y);
    final playArea = _playArea?.intersect(viewport) ?? viewport.deflate(8);
    if (playArea.isEmpty) return;

    if (_followChef && players.isNotEmpty) {
      // Keep nearby stations readable across portrait and landscape layouts.
      camera.viewfinder.zoom =
          max(1.05, max(viewport.width / 470, viewport.height / 465));
      _trackChef(viewport.center - playArea.center, 1);
      return;
    }

    final area = projection.bounds;
    final zoom =
        min(playArea.width / area.width, playArea.height / area.height);
    final center = area.center + (viewport.center - playArea.center) / zoom;
    camera.viewfinder.zoom = zoom;
    camera.viewfinder.position = Vector2(center.dx, center.dy);
  }

  void _trackChef(Offset screenOffset, double blend) {
    final chef = players[_localTouchPlayerIndex];
    final viewfinder = camera.viewfinder;
    final target = projection.project(chef.x, chef.y).translate(0, -14) +
        screenOffset / viewfinder.zoom;
    final position = viewfinder.position;
    final x = target.dx - position.x;
    final y = target.dy - position.y;
    // Settle once the residual movement is smaller than a screen pixel.
    if (x.abs() + y.abs() < .25 / viewfinder.zoom) return;
    viewfinder.position =
        Vector2(position.x + x * blend, position.y + y * blend);
  }

  void _followLocalChef(double dt) {
    if (!_followChef || players.isEmpty) return;
    final viewport = Rect.fromLTWH(0, 0, size.x, size.y);
    final playArea = _playArea!.intersect(viewport);
    if (playArea.isEmpty) return;
    _trackChef(viewport.center - playArea.center, 1 - exp(-12 * dt));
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
    if (finished) return;
    if (!isLoaded) {
      super.update(dt);
      return;
    }
    if (!isClient && elapsed + dt >= level.duration) {
      elapsed = level.duration;
      orders.active.clear();
      _finish();
      _publishSnapshotIfHost(dt);
      _pushHud();
      return;
    }
    super.update(dt);
    if (finished) return;

    if (isClient) {
      _updateClient(dt);
      _followLocalChef(dt);
      return;
    }

    final previousTravel = transportTime;
    final wasStopped = level.serviceStops?.stopped(elapsed);
    elapsed += dt;
    _deliveries.removeWhere((d) => elapsed - d.servedAt >= _Handoff.duration);
    if (wasStopped != null &&
        wasStopped != level.serviceStops!.stopped(elapsed)) {
      showMessage(
          wasStopped ? 'Tram departing' : 'Platform stop · belts paused', 1.2);
    }
    scoring.update(dt);

    plates.beginFrame();
    for (final id in network?.disconnectedPlayerIds ?? const <int>{}) {
      if (_recoveredPlayers.add(id)) {
        showMessage('Chef disconnected — practice run', 6);
        final p = _playerById(id);
        if (p?.held?.plateId != null) plates.queueDirty(p!.held!.plateId!);
        if (p != null) p.held = null;
      }
    }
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
    _advanceBelts(transportTime - previousTravel);

    if (elapsed >= level.duration) {
      _finish();
    }
    _publishSnapshotIfHost(dt);
    _followLocalChef(dt);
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
      final ground =
          IsometricProjection.groundDirection(_joystick.x, _joystick.y);
      dx = ground.dx;
      dy = ground.dy;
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
      completedDishes: orders.completedDishes,
      missedOrders: orders.missedOrders,
      deliveries: List.of(_deliveries),
      plateState: plates.toJson(),
      floorItems: [
        for (final f in floorItems)
          FloorItemSnapshot(x: f.gx, y: f.gy, item: f.item.netId)
      ],
      players: [
        for (final p in players)
          PlayerSnapshot(
            id: p.playerId,
            x: p.position.x,
            y: p.position.y,
            facingX: p.facingCardinal.x,
            facingY: p.facingCardinal.y,
            movementDirection: p.movementDirection,
            moving: p.moving,
            sprinting: p.sprinting,
            held: p.held?.netId,
          ),
      ],
      stations: [
        for (final st in stations)
          if (st.item != null || st.progress > 0)
            StationSnapshot(
              index: grid.index(st.gx, st.gy),
              item: st.item?.netId,
              progress: st.progress,
              cooking: st.cooking,
              effect: _desiredStationEffects[grid.index(st.gx, st.gy)],
            ),
      ],
      fireTiles: fire.burning.toList(growable: false),
      orders: [
        for (final o in orders.active)
          OrderSnapshot(
            id: o.id,
            initialPatience: o.initialPatience,
            label: o.recipe.label,
            icons: o.recipe.iconNames(ContentDatabase.instance!.items.asMap),
            fraction: o.fraction,
            dishSprite: o.recipe.dishSpriteName,
          ),
      ],
    );
  }

  /// Client: adopt the host's authoritative state.
  void _applySnapshot(GameSnapshot snap) {
    elapsed = snap.elapsed;
    orders.completedDishes = snap.completedDishes;
    orders.missedOrders = snap.missedOrders;
    if (snap.plateState.isNotEmpty) {
      plates = PlateInventory.fromJson(snap.plateState);
    }
    floorItems
      ..clear()
      ..addAll(snap.floorItems
          .map((f) => FloorItem(f.x, f.y, Item.fromNetId(f.item))));
    scoring.score = snap.score;
    scoring.combo = snap.combo;
    _message = snap.message;
    _messageUntil = snap.message.isEmpty ? -1 : elapsed + 0.75;

    for (final ps in snap.players) {
      final p = _playerById(ps.id);
      if (p == null) continue;
      p.position.setValues(ps.x, ps.y);
      p.facing = Vector2(ps.facingX, ps.facingY);
      p.movementDirection = ps.movementDirection;
      p.moving = ps.moving;
      p.sprinting = ps.sprinting;
      p.held = ps.held == null ? null : Item.fromNetId(ps.held!);
    }

    for (final st in stations) {
      st.item = null;
      st.progress = 0;
      st.cooking = false;
    }
    _desiredStationEffects.clear();
    for (final ss in snap.stations) {
      final st = _stationByIndex[ss.index];
      if (st == null) continue;
      st.item = ss.item == null ? null : Item.fromNetId(ss.item!);
      st.progress = ss.progress;
      st.cooking = ss.cooking;
      if (ss.effect != null) _desiredStationEffects[ss.index] = ss.effect!;
    }

    fire.burning
      ..clear()
      ..addAll(snap.fireTiles);

    _syncStationEffects();
    _netOrders = snap.orders;
    _deliveries = snap.deliveries;
  }

  void _finish() {
    finished = true;
    unawaited(audioManager.stopBgm());
    AudioManager.instance.playSfx(AudioManager.sfxWin, volume: 1.0);
    final stars = config.starsFor(orders.completedDishes);
    final practice = network?.practice ?? false;
    network?.reportOutcome(MatchFinish(
        score: scoring.score,
        stars: stars,
        completedDishes: orders.completedDishes,
        missedOrders: orders.missedOrders,
        matchConfig: config.toJson(),
        runId: runId,
        practice: practice));
    onFinished(GameResult(
        level: level,
        score: scoring.score,
        stars: stars,
        config: config,
        completedDishes: orders.completedDishes,
        missedOrders: orders.missedOrders,
        runId: runId,
        practice: practice,
        mode: isNetworked
            ? 'lanCoop'
            : (playerCount > 1 ? 'localCoop' : 'solo')));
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
    if (stationAt(tile[0], tile[1]) == null) {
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
    p.faceMovement(dx, dy);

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
    return atan2((facing.x + facing.y) / 2, facing.x - facing.y);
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

  bool gateClosed(GalleyGate gate) {
    if (!gate.scheduledClosed(elapsed)) return false;
    // Let the last chef clear the whole footprint before the arm rises.
    final clearance = gate.footprint.inflate(Player.hitRadius);
    return !players.any((p) => clearance.contains(p.position.toOffset()));
  }

  /// True if a pixel (game coordinates) lies on a walkable, non-burning tile.
  bool isPixelFree(double px, double py) {
    final gx = ((px - worldOffsetX) / Grid.tileSize).floor();
    final gy = ((py - worldOffsetY) / Grid.tileSize).floor();
    if (!grid.walkable(gx, gy)) return false;
    final gate = gates[grid.index(gx, gy)];
    if (gate != null && gateClosed(gate)) return false;
    if (fire.isBurning(gx, gy)) return false;
    return true;
  }

  // ---------------------------------------------------------------
  // Interactions (GDD 4.2)
  // ---------------------------------------------------------------

  Station? stationAt(int x, int y) {
    if (!grid.inside(x, y)) return null;
    for (final cart in carts) {
      final pos = cart.position(transportTime);
      if ((pos.dx / Grid.tileSize).floor() == x &&
          (pos.dy / Grid.tileSize).floor() == y) {
        return cart.station;
      }
    }
    final fixed = _stationByIndex[grid.index(x, y)];
    return fixed?.tileDef.id == 'rail_cart' ? null : fixed;
  }

  void _advanceBelts(double dt) {
    if (_belts.isEmpty) return;
    final received = <Station>{};
    for (final belt in _belts) {
      if (belt.item == null || received.contains(belt)) continue;
      final drive = belt.behavior as ConveyorBehavior;
      final next = stationAt(belt.gx + drive.dx, belt.gy + drive.dy);
      if (next == null ||
          next.item != null ||
          (next.behavior is! ConveyorBehavior &&
              next.behavior is! StorageBehavior)) {
        belt.progress = 0;
        continue;
      }
      belt.progress += dt * drive.speed / Grid.tileSize;
      if (belt.progress >= 1) {
        next.item = belt.item;
        next.progress = 0;
        belt.item = null;
        belt.progress = 0;
        received.add(next);
      }
    }
  }

  void _onInteract(Player p) {
    final t = p.facingTile;
    final st = stationAt(t[0], t[1]);
    if (st == null) return;

    switch (st.behavior) {
      case DispenserBehavior(item: final itemId):
        if (itemId == 'plate') {
          if (p.held == null) {
            final id = plates.takeClean();
            if (id == null) {
              showMessage('No clean plates — wash dishes');
              return;
            }
            p.held = Item.plate(plateId: id);
          } else if (p.held!.isEmptyPlate &&
              !p.held!.dirty &&
              p.held!.plateId != null) {
            if (plates.returnClean(p.held!.plateId!)) p.held = null;
          }
          return;
        }
        if (p.held == null) {
          p.held = Item.ingredient(itemId);
          AudioManager.instance.playSfx(AudioManager.sfxPickup);
        }
        break;
      case TrashBehavior():
        _useTrash(p);
        break;
      case ServingBehavior():
        _serve(p, st);
        break;
      case ProcessorBehavior():
        if (_isWasher(st)) {
          final held = p.held;
          if (held != null &&
              held.isPlate &&
              held.dirty &&
              held.plateId != null) {
            if (plates.queueDirty(held.plateId!)) p.held = null;
          }
          return;
        }
        _useStorageStation(p, st);
        break;
      case CookerBehavior():
      case StorageBehavior():
        _useStorageStation(p, st);
        break;
      case ConveyorBehavior():
        _useStorageStation(p, st);
        break;
      case null:
        break;
    }
  }

  void _useTrash(Player p) {
    final h = p.held;
    if (h == null) return;
    AudioManager.instance.playSfx(AudioManager.sfxTrash);
    if (h.isPlate) {
      h.dirty = h.dirty || h.plateContents.isNotEmpty;
      h.plateContents.clear();
    } else {
      p.held = null;
    }
  }

  void _serve(Player p, Station pass) {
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
        final order = result.order!;
        _deliveries.add(DeliverySnapshot(
          sequence: orders.completedDishes,
          orderId: order.id,
          stationIndex: grid.index(pass.gx, pass.gy),
          dishSprite: order.recipe.dishSpriteName,
          servedAt: elapsed,
        ));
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
    // Return immediately to the shared dirty queue, never to the chef's hands.
    if (h.plateId != null) plates.queueDirty(h.plateId!);
    p.held = null;
  }

  void _useStorageStation(Player p, Station st) {
    final heldItem = p.held;
    final onStation = st.item;

    // Pick up.
    if (heldItem == null && onStation != null) {
      if (st.behavior is CookerBehavior) {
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
      if (st.behavior is CookerBehavior) {
        // Only items with cook stages go on a cooker (e.g. raw patties).
        if (heldItem.isPlate) return;
        final def = ContentDatabase.instance?.items.maybe(heldItem.itemId!);
        if (def == null || def.cookStages.isEmpty) return;
        st.item = heldItem;
        st.cooking = true;
        st.progress = 0;
        p.held = null;
        AudioManager.instance.playSfx(AudioManager.sfxPlace);
        return;
      }
      final processor = st.behavior;
      if (processor is ProcessorBehavior && processor.accepts.isNotEmpty) {
        // Restricted processors (e.g. the sink) only accept listed inputs.
        if (!processor.accepts.contains(_inputKeyFor(heldItem))) return;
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

  /// The key a processor looks up in `accepts` / `produces` for [item]:
  /// the item id for ingredients, `plate` / `plate_dirty` for plates.
  static String _inputKeyFor(Item item) {
    if (!item.isPlate) return item.itemId!;
    return item.dirty ? 'plate_dirty' : 'plate';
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
        plate.plateContents.length >= config.maxPlateIngredients ||
        !(ContentDatabase.instance?.items.maybe(food.itemId!)?.platable ??
            false)) {
      return false;
    }

    plate.plateContents.add(food.itemId!);
    if (food == onStation) {
      st.item = null;
      st.progress = 0;
    } else {
      p.held = null;
    }
    AudioManager.instance.playSfx(AudioManager.sfxPlace);
    return true;
  }

  bool _isWasher(Station st) =>
      st.behavior is ProcessorBehavior &&
      (st.behavior as ProcessorBehavior).produces['plate_dirty'] == 'plate';

  /// Held-key interactions: processors (chopping, washing) and fire (1 s).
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

    final st = stationAt(t[0], t[1]);
    if (st == null) return false;
    if (_isWasher(st)) {
      if (p.held != null) return false;
      final index = grid.index(st.gx, st.gy);
      final behavior = st.behavior as ProcessorBehavior;
      final completed = plates.wash(index, p.playerId, dt,
          behavior.holdSeconds * config.manualDurationMultiplier);
      st.progress = plates.progressAt(index);
      if (st.progress > 0 && behavior.effect != null) {
        _markStationEffect(st, behavior.effect!);
      }
      if (completed) showMessage('Clean plate returned to rack', .8);
      return true;
    }
    if (st.item == null) return false;
    final behavior = st.behavior;
    if (behavior is ProcessorBehavior) {
      final output = behavior.produces[_inputKeyFor(st.item!)];
      if (output != null) {
        final effect = behavior.effect;
        if (effect != null) _markStationEffect(st, effect);
        st.progress +=
            dt / (behavior.holdSeconds * config.manualDurationMultiplier);
        if (st.progress >= 1) {
          if (output == 'plate') {
            st.item!.dirty = false;
          } else {
            st.item = Item.ingredient(output);
          }
          st.progress = 0;
          final message = behavior.doneMessage;
          if (message != null) showMessage(message);
          final sfx = behavior.doneSfx;
          if (sfx != null) AudioManager.instance.playSfx(sfx);
        }
        return true;
      }
    }
    if (!frame.interactPressed) {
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
  // Cookers (GDD 4.4): per-item cook stages drive the transformation
  // timeline (patty: done at 8 s, warning window, burnt at 18 s).
  // ---------------------------------------------------------------

  /// Cook stages governing the item currently on a cooker. Items transform
  /// as they cook (patty_raw -> patty_cooked), so an item without its own
  /// stages inherits the stages of whichever item transforms into it.
  List<CookStage>? _cookStagesFor(String itemId) {
    final items = ContentDatabase.instance?.items;
    if (items == null) return null;
    final own = items.maybe(itemId)?.cookStages;
    if (own != null && own.isNotEmpty) return _scaledStages(own);
    for (final def in items.all) {
      if (def.cookStages.any((stage) => stage.becomes == itemId)) {
        return _scaledStages(def.cookStages);
      }
    }
    return null;
  }

  List<CookStage> _scaledStages(List<CookStage> stages) => [
        for (final stage in stages)
          CookStage(
              at: stages.first.at +
                  (stage.at - stages.first.at) * config.burnGraceMultiplier,
              becomes: stage.becomes,
              warn: stage.warn,
              sfx: stage.sfx,
              message: stage.message),
      ];

  void _updateStoves(double dt) {
    for (final st in stations) {
      if (st.behavior is! CookerBehavior || !st.cooking || st.item == null) {
        continue;
      }
      final item = st.item!;
      if (item.isPlate || item.itemId == null) {
        st.cooking = false;
        continue;
      }
      final stages = _cookStagesFor(item.itemId!);
      if (stages == null || stages.isEmpty) {
        st.cooking = false;
        continue;
      }
      st.progress += dt;
      for (final stage in stages) {
        if (st.progress >= stage.at && st.item!.itemId != stage.becomes) {
          st.item = Item.ingredient(stage.becomes);
          final sfx = stage.sfx;
          if (sfx != null) AudioManager.instance.playSfx(sfx);
          final message = stage.message;
          if (message != null) showMessage(message);
        }
      }
      // The final stage is terminal (e.g. burnt): stop the clock there.
      final last = stages.last;
      if (st.progress >= last.at && st.item!.itemId == last.becomes) {
        st.cooking = false;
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
    final st = stationAt(gx, gy);
    final behavior = st?.behavior;
    // Cookers and restricted processors (stove, sink) reject thrown items.
    final rejectsThrows = behavior is CookerBehavior ||
        (behavior is ProcessorBehavior && behavior.accepts.isNotEmpty);
    if (st != null && st.canHoldItem && st.item == null && !rejectsThrows) {
      st.item = t.item;
      st.progress = 0;
      return;
    }
    if (grid.walkable(gx, gy)) {
      floorItems.add(FloorItem(gx, gy, t.item));
    } else if (t.item.plateId != null) {
      plates.queueDirty(t.item.plateId!);
    }
    // Recover reusable plates even when a throw lands outside the kitchen.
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
                    dishIcon: o.dishSprite,
                  ))
              .toList(growable: false)
          : orders.active
              .map((o) => OrderView(
                    label: o.recipe.label,
                    icons: o.recipe
                        .iconNames(ContentDatabase.instance!.items.asMap),
                    fraction: o.fraction,
                    dishIcon: o.recipe.dishSpriteName,
                    reward: o.recipe.baseScore,
                  ))
              .toList(growable: false),
      message: elapsed < _messageUntil ? _message : '',
      levelName: level.name,
      completedDishes: orders.completedDishes,
      dishTargets: config.dishTargets,
      cleanPlates: plates.cleanCount,
      dirtyPlates: plates.dirtyTotal,
      difficulty: config.difficulty.label,
    );
  }
}
