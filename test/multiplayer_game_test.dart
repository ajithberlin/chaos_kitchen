import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/chaos_kitchen_game.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/components/order.dart';
import 'package:chaos_kitchen/game/components/player.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';
import 'package:chaos_kitchen/net/net_config.dart';
import 'package:chaos_kitchen/net/network_bridge.dart';
import 'package:chaos_kitchen/net/protocol.dart';

List<LobbyPlayer> roster6() => [
      for (var i = 0; i < kMaxPlayers; i++)
        LobbyPlayer(
          id: i,
          name: 'P$i',
          character: characterForSlot(i),
          isHost: i == 0,
        ),
    ];

/// Host-side bridge stub: records published snapshots and serves remote input
/// with the same one-shot consumption the real host uses.
class FakeHostBridge implements NetworkBridge {
  FakeHostBridge(this._roster);

  final List<LobbyPlayer> _roster;
  final Map<int, InputFrame> inputs = <int, InputFrame>{};
  GameSnapshot? lastSnapshot;

  @override
  bool get isHost => true;

  @override
  int get localPlayerId => 0;

  @override
  List<LobbyPlayer> get roster => _roster;

  @override
  int get playerCount => _roster.length;

  @override
  InputFrame? remoteInput(int id) {
    final frame = inputs[id];
    if (frame == null) return null;
    final copy = frame.copy();
    frame.clearPressed();
    return copy;
  }

  @override
  void sendLocalInput(InputFrame frame) {}

  @override
  void publishSnapshot(GameSnapshot snapshot) => lastSnapshot = snapshot;

  @override
  GameSnapshot? latestSnapshot() => null;

  @override
  String? get startedLevelId => null;

  @override
  void reportFinished({required int score, required int stars}) {}

  @override
  ValueListenable<MatchFinish?>? get finishSignal => null;

  @override
  Future<void> dispose() async {}
}

/// Guest-side bridge stub: hands the game a canned snapshot and captures the
/// input frames the game sends upstream.
class FakeClientBridge implements NetworkBridge {
  FakeClientBridge(this._roster, this._localId);

  final List<LobbyPlayer> _roster;
  final int _localId;
  GameSnapshot? snapshot;
  final List<InputFrame> sent = <InputFrame>[];

  @override
  bool get isHost => false;

  @override
  int get localPlayerId => _localId;

  @override
  List<LobbyPlayer> get roster => _roster;

  @override
  int get playerCount => _roster.length;

  @override
  InputFrame? remoteInput(int id) => null;

  @override
  void sendLocalInput(InputFrame frame) => sent.add(frame);

  @override
  void publishSnapshot(GameSnapshot snapshot) {}

  @override
  GameSnapshot? latestSnapshot() => snapshot;

  @override
  String? get startedLevelId => '1-1';

  @override
  void reportFinished({required int score, required int stars}) {}

  @override
  ValueListenable<MatchFinish?>? get finishSignal => null;

  @override
  Future<void> dispose() async {}
}

Future<void> loadGame(WidgetTester tester, ChaosKitchenGame game) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(GameWidget<ChaosKitchenGame>(game: game));
    await tester.pump();
    await game.toBeLoaded();
    await game.ready();
  });
  await tester.tap(find.byType(GameWidget<ChaosKitchenGame>));
  await tester.pump();
}

ChaosKitchenGame buildGame(NetworkBridge bridge, List<LobbyPlayer> roster) =>
    ChaosKitchenGame(
      level: ContentDatabase.instance!.levels.byId('1-1'),
      playerCount: roster.length,
      onFinished: (_) {},
      network: bridge,
      roster: roster,
      localPlayerId: bridge.localPlayerId,
    );

void main() {
  group('networked game - host', () {
    testWidgets('spawns one player per roster seat with slot characters',
        (tester) async {
      final roster = roster6();
      final game = buildGame(FakeHostBridge(roster), roster);
      await loadGame(tester, game);

      expect(game.isNetworked, isTrue);
      expect(game.isClient, isFalse);
      expect(game.players.length, kMaxPlayers);
      expect(game.players.first.isLocal, isTrue);
      expect(game.players.skip(1).every((p) => !p.isLocal), isTrue);

      for (var i = 0; i < kMaxPlayers; i++) {
        expect(game.players[i].playerId, i);
        expect(game.players[i].characterId, characterForSlot(i));
      }

      final spawns = game.players
          .map((p) => '${p.position.x.round()},${p.position.y.round()}')
          .toSet();
      expect(spawns.length, kMaxPlayers, reason: 'spawns should not overlap');
    });

    testWidgets('applies remote input and publishes a snapshot',
        (tester) async {
      final roster = roster6();
      final bridge = FakeHostBridge(roster);
      final game = buildGame(bridge, roster);
      await loadGame(tester, game);

      bridge.inputs[1] = InputFrame(moveX: -1, moveY: 1);
      final beforeX = game.players[1].position.x;
      game.update(1 / 15);
      game.update(1 / 15);

      expect(game.players[1].position.x, lessThan(beforeX));
      expect(bridge.lastSnapshot, isNotNull);
      expect(bridge.lastSnapshot!.players.length, kMaxPlayers);

      final remote = bridge.lastSnapshot!.players.firstWhere((p) => p.id == 1);
      expect(remote.facingX, -1);
      expect(remote.facingY, 0);
      expect(remote.movementDirection, 'left');
    });

    testWidgets('a delivery names the matched order and the pass used',
        (tester) async {
      final roster = roster6().take(2).toList();
      final bridge = FakeHostBridge(roster);
      final game = ChaosKitchenGame(
        level: ContentDatabase.instance!.levels.byId('1-6'),
        playerCount: roster.length,
        onFinished: (_) {},
        network: bridge,
        roster: roster,
      );
      await loadGame(tester, game);
      final recipes = ContentDatabase.instance!.recipes;
      game.orders.active.addAll([
        Order(recipes.byId('burger'), id: 1),
        Order(recipes.byId('salad'), id: 2),
      ]);
      final cloche =
          game.stations.singleWhere((s) => s.tileDef.id == 'serving_cloche');
      final chef = game.players.first;
      chef.position = game.grid.tileCenter(cloche.gx + 1, cloche.gy);
      chef.facing.setValues(-1, 0);
      chef.held = Item.plate(plateId: game.plates.takeClean())
        ..plateContents.add('tomato_chopped');
      game.setTouchKey(chef.controls.interact, true);
      game.update(1 / 15);
      game.setTouchKey(chef.controls.interact, false);

      final snap = GameSnapshot.fromJson(bridge.lastSnapshot!.toJson());
      expect(snap.orders.single.id, 1);
      expect(snap.orders.single.dishSprite, recipes.byId('burger').plateSprite);
      final delivery = snap.deliveries.single;
      expect(delivery.orderId, 2);
      expect(delivery.stationIndex, game.grid.index(cloche.gx, cloche.gy));
      expect(delivery.dishSprite, recipes.byId('salad').plateSprite);
    });

    testWidgets('consumes a remote press exactly once', (tester) async {
      final roster = roster6();
      final bridge = FakeHostBridge(roster);
      final game = buildGame(bridge, roster);
      await loadGame(tester, game);

      final frame = InputFrame(interactPressed: true);
      bridge.inputs[1] = frame;

      game.update(1 / 60);
      expect(frame.interactPressed, isFalse,
          reason: 'the host should consume the one-shot press');
    });
  });

  group('networked game - client', () {
    testWidgets('repeated delivery snapshots animate a customer once',
        (tester) async {
      final roster = roster6().take(2).toList();
      final bridge = FakeClientBridge(roster, 1);
      final game = buildGame(bridge, roster);
      await loadGame(tester, game);
      final pass =
          game.stations.singleWhere((s) => s.tileDef.id == 'serving_window');
      final renderer = game.world.children.whereType<KitchenRenderer>().single;
      bridge.snapshot = GameSnapshot(
        elapsed: 12,
        score: 40,
        combo: 1,
        multiplier: 1,
        message: '',
        players: const [],
        stations: const [],
        fireTiles: const [],
        orders: const [],
        completedDishes: 1,
        deliveries: [
          DeliverySnapshot(
            sequence: 1,
            orderId: 1,
            stationIndex: game.grid.index(pass.gx, pass.gy),
            dishSprite: 'plate_salad',
            servedAt: 12,
          ),
        ],
      );

      game.update(1 / 60);
      game.update(1 / 60);
      expect(renderer.visibleCustomers, 1);
      for (var i = 0; i < 100; i++) {
        game.update(1 / 60);
      }
      expect(renderer.visibleCustomers, 0);
    });

    testWidgets('sends local input and renders the host snapshot',
        (tester) async {
      final roster = roster6();
      final bridge = FakeClientBridge(roster, 2);
      final game = buildGame(bridge, roster);
      await loadGame(tester, game);

      expect(game.isClient, isTrue);

      final station =
          game.stations.firstWhere((s) => s.tileDef.id == 'counter');
      final stationIndex = game.grid.index(station.gx, station.gy);
      final fireIndex = game.grid.index(1, 1);

      bridge.snapshot = GameSnapshot(
        elapsed: 42,
        score: 300,
        combo: 2,
        multiplier: 1.2,
        message: 'Nice!',
        players: [
          for (var i = 0; i < kMaxPlayers; i++)
            PlayerSnapshot(
              id: i,
              x: 50.0 + i * 10,
              y: 60,
              facingX: 1,
              facingY: 0,
              moving: true,
              sprinting: false,
              held: i == 2 ? 'tomato_raw' : null,
            ),
        ],
        stations: [
          StationSnapshot(
            index: stationIndex,
            item: 'plate_dirty',
            progress: 0.4,
            cooking: false,
          ),
        ],
        fireTiles: [fireIndex],
        orders: const [
          OrderSnapshot(
            label: 'Burger',
            icons: ['plate_empty', 'bun'],
            fraction: 0.5,
          ),
        ],
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      for (var i = 0; i < 3; i++) {
        game.update(1 / 60);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);

      final local = game.players[2];
      expect(local.position.x, closeTo(70, 0.01));
      expect(local.position.y, closeTo(60, 0.01));
      expect(local.facing.x, 1);
      expect(local.held?.spriteName, 'tomato_raw');

      expect(game.elapsed, closeTo(42, 0.01));
      expect(game.scoring.score, 300);
      expect(game.scoring.combo, 2);

      expect(station.item?.spriteName, 'plate_dirty');
      expect(station.progress, closeTo(0.4, 0.01));
      expect(game.fire.burning.contains(fireIndex), isTrue);

      expect(game.hud.value.orders.single.label, 'Burger');
      expect(bridge.sent, isNotEmpty);
      expect(bridge.sent.last.moveX, 1);
    });

    testWidgets('remote movement drives animation independently of facing',
        (tester) async {
      final roster = roster6();
      final bridge = FakeClientBridge(roster, 0);
      final game = buildGame(bridge, roster);
      await loadGame(tester, game);

      bridge.snapshot = GameSnapshot(
        elapsed: 1,
        score: 0,
        combo: 0,
        multiplier: 1,
        message: '',
        players: [
          for (var i = 0; i < kMaxPlayers; i++)
            PlayerSnapshot(
              id: i,
              x: 40.0,
              y: 40.0,
              facingX: 1,
              facingY: 0,
              movementDirection: i.isEven ? 'right' : null,
              moving: false,
              sprinting: false,
            ),
        ],
        stations: const [],
        fireTiles: const [],
        orders: const [],
      );

      // Two ticks: the first applies the snapshot, the second lets the player
      // component recompute its animation row from the new facing.
      game.update(1 / 60);
      game.update(1 / 60);

      for (final player in game.players) {
        expect(player.facing.x, 1);
        expect(player.facing.y, 0);
        expect(player.animationName,
            player.playerId.isEven ? 'idle_right' : 'idle_down_right');
        expect(characterNeedsHorizontalMirror(player.animationName), isTrue);
      }
    });
  });
}
