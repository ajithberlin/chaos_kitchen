import 'dart:convert';
import 'dart:io';

import 'package:chaos_kitchen/net/network_bridge.dart';
import 'package:chaos_kitchen/game/systems/match_balance.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/net/client_session.dart';
import 'package:chaos_kitchen/net/connectivity.dart';
import 'package:chaos_kitchen/net/host_session.dart';
import 'package:chaos_kitchen/net/net_config.dart';
import 'package:chaos_kitchen/net/protocol.dart';

Future<void> pump([int ms = 120]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

HostSession newHost({int port = 0}) => HostSession(
      roomName: 'Test Room',
      hostName: 'HOST',
      hostCharacter: 'cat',
      port: port,
    );

void main() {
  group('protocol codec', () {
    test('tracked plates keep identity through cloning and the wire', () {
      final plate = Item.plate(plateId: 5)..plateContents.add('bun');
      expect(Item.fromNetId(plate.netId).plateId, 5);
      expect(Item.fromNetId(plate.netId).plateContents, ['bun']);
      plate.dirty = true;
      expect(Item.fromNetId(plate.netId).dirty, true);
      expect(plate.clone().plateId, 5);
    });
    test('ck3 carries authoritative outcome and rejects ck2', () {
      expect(kNetProtocolVersion, 'ck3');
      expect(NetMessage.decode('{"v":"ck2","t":"finish","d":{}}'), isNull);
      final outcome = MatchFinish.fromJson(const MatchFinish(
              score: 1,
              stars: 2,
              completedDishes: 7,
              missedOrders: 3,
              runId: 'run',
              matchConfig: {'difficulty': 'hard'},
              practice: true)
          .toJson());
      expect(outcome.completedDishes, 7);
      expect(outcome.missedOrders, 3);
      expect(outcome.runId, 'run');
      expect(outcome.practice, isTrue);
      expect(outcome.matchConfig?['difficulty'], 'hard');
    });

    test('lobby state round-trips with six players', () {
      final state = LobbyState(
        roomName: 'Kitchen',
        players: [
          for (var i = 0; i < kMaxPlayers; i++)
            LobbyPlayer(
              id: i,
              name: 'P$i',
              character: characterForSlot(i),
              ready: i.isOdd,
              isHost: i == 0,
            ),
        ],
      );
      final decoded = LobbyState.fromJson(state.toJson());
      expect(decoded.roomName, 'Kitchen');
      expect(decoded.count, kMaxPlayers);
      expect(decoded.players.first.isHost, isTrue);
      expect(decoded.players[1].ready, isTrue);
      expect(decoded.players[2].character, characterForSlot(2));
    });

    test('game snapshot round-trips every section', () {
      const snapshot = GameSnapshot(
        elapsed: 12.5,
        score: 340,
        combo: 3,
        multiplier: 1.3,
        message: 'PERFECT!',
        players: [
          PlayerSnapshot(
            id: 0,
            x: 48,
            y: 96,
            facingX: -1,
            facingY: 0,
            moving: true,
            sprinting: false,
            held: 'tomato_raw',
            movementDirection: 'left',
          ),
        ],
        stations: [
          StationSnapshot(
              index: 17, item: 'plate_dirty', progress: 0.5, cooking: true),
        ],
        fireTiles: [3, 4, 5],
        floorItems: [
          FloorItemSnapshot(x: 3, y: 4, item: 'tracked:2:plate_empty')
        ],
        orders: [
          OrderSnapshot(
            label: 'Burger',
            icons: ['plate_empty', 'bun', 'patty_cooked'],
            fraction: 0.75,
          ),
        ],
      );

      final decoded = GameSnapshot.fromJson(snapshot.toJson());
      expect(decoded.floorItems.single.item, 'tracked:2:plate_empty');
      expect(decoded.elapsed, closeTo(12.5, 0.01));
      expect(decoded.score, 340);
      expect(decoded.combo, 3);
      expect(decoded.multiplier, closeTo(1.3, 0.01));
      expect(decoded.players.single.held, 'tomato_raw');
      expect(decoded.players.single.facingX, -1);
      expect(decoded.players.single.movementDirection, 'left');
      expect(decoded.stations.single.cooking, isTrue);
      expect(decoded.stations.single.progress, closeTo(0.5, 0.01));
      expect(decoded.fireTiles, [3, 4, 5]);
      expect(decoded.orders.single.icons, contains('patty_cooked'));
    });

    test('input frame keeps one-shot press flags', () {
      final frame = InputFrame(
        moveX: 1,
        moveY: -1,
        sprint: true,
        interactHeld: true,
        interactPressed: true,
        throwPressed: true,
        dominantAxis: 1,
      );
      final decoded = InputFrame.fromJson(frame.toJson());
      expect(decoded.moveX, 1);
      expect(decoded.moveY, -1);
      expect(decoded.sprint, isTrue);
      expect(decoded.interactHeld, isTrue);
      expect(decoded.interactPressed, isTrue);
      expect(decoded.throwPressed, isTrue);
      expect(decoded.dominantAxis, 1);

      decoded.clearPressed();
      expect(decoded.interactPressed, isFalse);
      expect(decoded.throwPressed, isFalse);
      expect(decoded.interactHeld, isTrue);
    });

    test('envelope rejects wrong version and garbage', () {
      final encoded = NetMessage(
        NetMessageType.beacon,
        const {'room': 'A'},
      ).encode();
      expect(NetMessage.decode(encoded)?.type, NetMessageType.beacon);
      expect(NetMessage.decode('not json'), isNull);
      expect(
        NetMessage.decode('{"v":"other","t":"beacon","d":{}}'),
        isNull,
      );
    });

    test('room beacon decodes to a joinable RoomInfo', () {
      final beacon = NetMessage(NetMessageType.beacon, <String, dynamic>{
        'room': 'Chaos Room 123',
        'host': 'HOST',
        'count': 3,
        'max': kMaxPlayers,
        'port': kGamePort,
      });
      final decoded = NetMessage.decode(beacon.encode())!;
      final room = RoomInfo.fromJson(decoded.data, '192.168.43.1');
      expect(room.roomName, 'Chaos Room 123');
      expect(room.hostAddress, '192.168.43.1');
      expect(room.playerCount, 3);
      expect(room.isFull, isFalse);
    });
  });

  group('join targets', () {
    test('encodes and decodes the QR payload', () {
      final encoded = encodeJoinTarget('192.168.43.1', kGamePort);
      expect(encoded, 'chaoskitchen://192.168.43.1:40404');
      final target = decodeJoinTarget(encoded)!;
      expect(target.address, '192.168.43.1');
      expect(target.port, kGamePort);
    });

    test('accepts ip:port and a bare ip', () {
      expect(decodeJoinTarget('10.0.0.5:50000')!.port, 50000);
      expect(decodeJoinTarget('10.0.0.5')!.port, kGamePort);
      expect(decodeJoinTarget('  10.0.0.5  ')!.address, '10.0.0.5');
    });

    test('rejects unusable payloads', () {
      expect(decodeJoinTarget(''), isNull);
      expect(decodeJoinTarget('hello world!'), isNull);
      expect(decodeJoinTarget('1.2.3.4:99999'), isNull);
    });
  });

  group('item net id reconstruction', () {
    test('every content item id round-trips to itself', () {
      const ids = [
        'tomato_raw',
        'tomato_chopped',
        'patty_raw',
        'patty_cooked',
        'patty_burnt',
        'bun',
        'ramen',
        'sushi',
        'pizza',
        'coffee',
        'latte',
        'milkshake',
        'matcha_latte',
      ];
      for (final id in ids) {
        expect(Item.fromNetId(id).netId, id,
            reason: 'item id $id should survive a network round-trip');
      }
    });

    test('plate states round-trip through their net encoding', () {
      expect(Item.fromNetId('plate_empty').netId, 'plate_empty');
      expect(Item.fromNetId('plate_dirty').netId, 'plate_dirty');
      expect(Item.fromNetId('plate:bun,patty_cooked').netId,
          'plate:bun,patty_cooked');
    });
  });

  group('host/client session', () {
    test('configuration and roster changes reset ready; match roster freezes',
        () async {
      final host = newHost();
      await host.start();
      host.configureMatch('1-1');
      final guest = ClientSession(playerName: 'Guest');
      await guest.connect('127.0.0.1', port: host.boundPort!);
      await guest.welcomed;
      await pump();
      guest.setReady(true);
      await pump();
      host.configureMatch('1-1', difficulty: GameDifficulty.hard);
      expect(host.lobby.value.canStart, isFalse);
      await pump();
      guest.setReady(true);
      await pump();
      host.startMatch('1-1', difficulty: GameDifficulty.hard);
      await pump();
      expect(guest.runId, host.runId);
      guest.sendLocalInput(InputFrame(moveX: 1));
      await pump();
      await guest.dispose();
      await pump();
      expect(host.playerCount, 2);
      expect(host.practice, isTrue);
      expect(host.disconnectedPlayerIds, {1});
      expect(host.remoteInput(1), isNull);
      final late = ClientSession(playerName: 'Late');
      await late.connect('127.0.0.1', port: host.boundPort!);
      await expectLater(late.welcomed, throwsA(anything));
      expect(late.error.value, contains('started'));
      await late.dispose();
      await host.dispose();
    });

    test('host loss after welcome surfaces an abort error', () async {
      final host = newHost();
      await host.start();
      final guest = ClientSession(playerName: 'Guest');
      await guest.connect('127.0.0.1', port: host.boundPort!);
      await guest.welcomed;
      await host.dispose();
      await pump();
      expect(guest.connectionError!.value, contains('closed'));
      await guest.dispose();
    });

    test('content mismatch is denied before seating a guest', () async {
      final host = newHost();
      await host.start();
      final socket = await Socket.connect('127.0.0.1', host.boundPort!);
      final response = socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first;
      socket.write('${NetMessage(NetMessageType.hello, {
            'name': 'Bad',
            'contentHash': 'different'
          }).encode()}\n');
      final denial = NetMessage.decode(await response)!;
      expect(denial.type, NetMessageType.deny);
      expect(denial.data['reason'], contains('mismatch'));
      expect(host.playerCount, 1);
      socket.destroy();
      await host.dispose();
    });

    test('host is player 0 and a guest joins the six-seat lobby', () async {
      final host = newHost();
      await host.start();
      expect(host.localPlayerId, 0);
      expect(host.lobby.value.count, 1);
      expect(host.lobby.value.players.single.isHost, isTrue);

      final client = ClientSession(playerName: 'Guest');
      await client.connect('127.0.0.1', port: host.boundPort!);
      final id = await client.welcomed;
      await pump();

      expect(id, 1);
      expect(host.lobby.value.count, 2);
      expect(client.lobby.value.count, 2);
      expect(client.lobby.value.playerById(1)?.name, 'Guest');

      client.setReady(true);
      await pump();
      expect(host.lobby.value.playerById(1)?.ready, isTrue);
      expect(host.lobby.value.canStart, isTrue);

      host.startMatch('1-1');
      await pump();
      expect(client.startedLevelId, '1-1');
      expect(client.lobby.value.started, isTrue);

      client.sendLocalInput(InputFrame(moveX: 1, interactPressed: true));
      await pump();
      final frame = host.remoteInput(1);
      expect(frame, isNotNull);
      expect(frame!.moveX, 1);
      expect(frame.interactPressed, isTrue);
      // One-shot press consumed so it cannot apply twice.
      expect(host.remoteInput(1)!.interactPressed, isFalse);

      host.publishSnapshot(const GameSnapshot(
        elapsed: 5,
        score: 10,
        combo: 0,
        multiplier: 1,
        message: '',
        players: [
          PlayerSnapshot(
            id: 0,
            x: 32,
            y: 32,
            facingX: 1,
            facingY: 0,
            moving: false,
            sprinting: false,
          ),
        ],
        stations: [],
        fireTiles: [],
        orders: [],
      ));
      await pump();
      expect(client.latestSnapshot()?.elapsed, closeTo(5, 0.01));

      host.reportFinished(score: 123, stars: 2);
      await pump();
      expect(client.finished.value?.score, 123);
      expect(client.finished.value?.stars, 2);

      await client.dispose();
      await pump();
      expect(host.lobby.value.count, 1);
      await host.dispose();
    });

    test('room caps at six players including the host', () async {
      final host = newHost();
      await host.start();

      final guests = <ClientSession>[];
      for (var i = 0; i < kMaxPlayers - 1; i++) {
        final guest = ClientSession(playerName: 'P${i + 1}');
        await guest.connect('127.0.0.1', port: host.boundPort!);
        await guest.welcomed;
        guests.add(guest);
      }
      await pump();
      expect(host.lobby.value.count, kMaxPlayers);

      final extra = ClientSession(playerName: 'TooMany');
      await extra.connect('127.0.0.1', port: host.boundPort!);
      await expectLater(extra.welcomed, throwsA(anything));
      await pump();
      expect(host.lobby.value.count, kMaxPlayers);
      expect(host.lobby.value.isFull, isTrue);

      for (final guest in guests) {
        await guest.dispose();
      }
      await extra.dispose();
      await host.dispose();
    });

    test('canStart requires every guest to be ready', () async {
      final host = newHost();
      await host.start();
      final guest = ClientSession(playerName: 'Guest');
      await guest.connect('127.0.0.1', port: host.boundPort!);
      await guest.welcomed;
      await pump();

      expect(host.lobby.value.canStart, isFalse);
      guest.setReady(true);
      await pump();
      expect(host.lobby.value.canStart, isTrue);

      await guest.dispose();
      await host.dispose();
    });
  });

  group('characters', () {
    test('characterForSlot cycles through the roster and wraps', () {
      expect(characterForSlot(0), kCharacterIds[0]);
      expect(characterForSlot(kCharacterIds.length), kCharacterIds[0]);
      expect(characterForSlot(kCharacterIds.length + 1), kCharacterIds[1]);
      for (var slot = 0; slot < kMaxPlayers; slot++) {
        expect(kCharacterIds.contains(characterForSlot(slot)), isTrue);
      }
    });

    test('networkCharacter falls back for unsupported avatars', () {
      expect(networkCharacter('dog', 0), 'dog');
      expect(networkCharacter('human', 2), 'human');
      expect(networkCharacter('', 1), characterForSlot(1));
    });
  });

  group('platform availability', () {
    test('multiplayer is disabled on web only', () {
      expect(multiplayerSupportedOn(isWeb: true), isFalse);
      expect(multiplayerSupportedOn(isWeb: false), isTrue);
    });
  });

  group('protocol edge cases', () {
    test('match finish round-trips', () {
      final decoded = MatchFinish.fromJson(
        const MatchFinish(score: 420, stars: 3).toJson(),
      );
      expect(decoded.score, 420);
      expect(decoded.stars, 3);
    });

    test('unknown message types and non-map payloads are rejected/sanitised',
        () {
      expect(
          NetMessage.decode('{"v":"$kNetProtocolVersion","t":"nope","d":{}}'),
          isNull);
      final sanitised =
          NetMessage.decode('{"v":"$kNetProtocolVersion","t":"lobby","d":42}');
      expect(sanitised?.type, NetMessageType.lobby);
      expect(sanitised?.data, isEmpty);
    });

    test('lobby state tolerates missing fields', () {
      final state = LobbyState.fromJson(const <String, dynamic>{});
      expect(state.roomName, 'Room');
      expect(state.count, 0);
      expect(state.started, isFalse);
      expect(state.playerById(9), isNull);
    });

    test('player snapshot tolerates a null held item', () {
      final snapshot = PlayerSnapshot.fromJson(
        const <dynamic>[3, 10, 20, 0, -1, 0, 0, null],
      );
      expect(snapshot.id, 3);
      expect(snapshot.facingY, -1);
      expect(snapshot.held, isNull);
      expect(snapshot.moving, isFalse);
    });

    test('input frame copy is independent of the original', () {
      final frame = InputFrame(moveX: 1, interactPressed: true);
      final copy = frame.copy();
      frame.clearPressed();
      expect(copy.interactPressed, isTrue);
      copy.moveX = 0;
      expect(frame.moveX, 1);
    });
  });

  group('connectivity mapping', () {
    test('maps wifi / ethernet / vpn to wifi', () {
      expect(
          linkKindFromResults(const [ConnectivityResult.wifi]), LinkKind.wifi);
      expect(linkKindFromResults(const [ConnectivityResult.ethernet]),
          LinkKind.wifi);
      expect(
          linkKindFromResults(const [ConnectivityResult.vpn]), LinkKind.wifi);
    });

    test('maps mobile, none and other', () {
      expect(linkKindFromResults(const [ConnectivityResult.mobile]),
          LinkKind.mobile);
      expect(
          linkKindFromResults(const [ConnectivityResult.none]), LinkKind.none);
      expect(linkKindFromResults(const [ConnectivityResult.bluetooth]),
          LinkKind.other);
      expect(linkKindFromResults(const []), LinkKind.none);
    });

    test('LinkStatus reports availability', () {
      const wifi = LinkStatus(LinkKind.wifi);
      expect(wifi.hasWifi, isTrue);
      expect(wifi.hasAny, isTrue);
      const none = LinkStatus(LinkKind.none);
      expect(none.hasWifi, isFalse);
      expect(none.hasAny, isFalse);
    });
  });

  group('session lifecycle', () {
    test('host returning to lobby aborts a running guest without rewards',
        () async {
      final host = newHost();
      await host.start();
      final guest = ClientSession(playerName: 'Guest');
      addTearDown(() async {
        await guest.dispose();
        await host.dispose();
      });
      await guest.connect('127.0.0.1', port: host.boundPort!);
      await guest.welcomed;
      host.configureMatch('1-1');
      await pump();
      guest.setReady(true);
      await pump();
      host.startMatch('1-1');
      await pump();
      await host.returnToLobby();
      await pump();
      expect(guest.error.value, contains('cancelled'));
      expect(guest.finished.value, isNull);
      expect(guest.lobby.value.started, false);
    });

    test('a room can finish and start a second configured shift', () async {
      final host = newHost();
      await host.start();
      final guest = ClientSession(playerName: 'Guest');
      addTearDown(() async {
        await guest.dispose();
        await host.dispose();
      });
      await guest.connect('127.0.0.1', port: host.boundPort!);
      await guest.welcomed;
      host.configureMatch('1-1');
      await pump();
      guest.setReady(true);
      await pump();
      host.startMatch('1-1');
      await pump();
      final firstRun = host.runId;
      host.reportOutcome(
          const MatchFinish(score: 10, stars: 1, completedDishes: 6));
      await pump();
      expect(guest.finished.value?.completedDishes, 6);
      await host.returnToLobby();
      await pump();
      expect(guest.lobby.value.started, false);
      expect(guest.finished.value, isNull);
      expect(host.lobby.value.canStart, false);
      guest.setReady(true);
      await pump();
      host.startMatch('1-1');
      await pump();
      expect(host.runId, isNot(firstRun));
      host.reportOutcome(
          const MatchFinish(score: 20, stars: 2, completedDishes: 9));
      await pump();
      expect(guest.finished.value?.completedDishes, 9);
    });

    test('guests are seated in order and get slot characters', () async {
      final host = newHost();
      await host.start();
      expect(host.startedLevelId, isNull);

      final first = ClientSession(playerName: 'First');
      await first.connect('127.0.0.1', port: host.boundPort!);
      await first.welcomed;
      final second = ClientSession(playerName: 'Second');
      await second.connect('127.0.0.1', port: host.boundPort!);
      await second.welcomed;
      await pump();

      final roster = host.lobby.value.players;
      expect(roster.map((p) => p.name), ['HOST', 'First', 'Second']);
      expect(roster[1].character, characterForSlot(1));
      expect(roster[2].character, characterForSlot(2));

      first.setReady(true);
      second.setReady(true);
      await pump();
      host.startMatch('1-3');
      await pump();
      expect(host.startedLevelId, '1-3');
      expect(first.startedLevelId, '1-3');
      expect(second.startedLevelId, '1-3');

      await first.dispose();
      await second.dispose();
      await host.dispose();
    });

    test('a guest leaving frees its seat', () async {
      final host = newHost();
      await host.start();
      final guest = ClientSession(playerName: 'Guest');
      await guest.connect('127.0.0.1', port: host.boundPort!);
      await guest.welcomed;
      await pump();
      expect(host.lobby.value.count, 2);

      await guest.dispose();
      await pump();
      expect(host.lobby.value.count, 1);
      expect(host.lobby.value.players.single.isHost, isTrue);
      await host.dispose();
    });

    test('a denied guest sees a reason', () async {
      final host = newHost();
      await host.start();
      final guests = <ClientSession>[];
      for (var i = 0; i < kMaxPlayers - 1; i++) {
        final guest = ClientSession(playerName: 'P$i');
        await guest.connect('127.0.0.1', port: host.boundPort!);
        await guest.welcomed;
        guests.add(guest);
      }
      final extra = ClientSession(playerName: 'Extra');
      await extra.connect('127.0.0.1', port: host.boundPort!);
      await expectLater(extra.welcomed, throwsA(anything));
      await pump();
      expect(extra.error.value, contains('full'));

      for (final guest in guests) {
        await guest.dispose();
      }
      await extra.dispose();
      await host.dispose();
    });

    test('sending input before connecting is a safe no-op', () async {
      final client = ClientSession(playerName: 'Lonely');
      expect(
        () => client.sendLocalInput(InputFrame(moveX: 1)),
        returnsNormally,
      );
      await client.dispose();
    });

    test('connecting to a closed port fails without an unhandled error',
        () async {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closedPort = probe.port;
      await probe.close();

      final client = ClientSession(playerName: 'Nobody');
      await expectLater(
        client.connect('127.0.0.1', port: closedPort),
        throwsA(anything),
      );
      await pump(20);
      expect(client.error.value, contains('Could not reach host'));
      await client.dispose();
    });

    test(
        'the host keeps playable choices and replaces unknown guest characters',
        () async {
      final host = newHost();
      await host.start();
      final human = ClientSession(playerName: 'Hero', character: 'human');
      final guest = ClientSession(playerName: 'Odd', character: 'unknown');
      addTearDown(() async {
        await guest.dispose();
        await human.dispose();
        await host.dispose();
      });
      await human.connect('127.0.0.1', port: host.boundPort!);
      final humanId = await human.welcomed;
      await guest.connect('127.0.0.1', port: host.boundPort!);
      final id = await guest.welcomed;
      await pump();

      expect(host.lobby.value.playerById(humanId)?.character, 'human');
      expect(host.lobby.value.playerById(id)?.character, characterForSlot(2));
    });
  });
}
