import 'dart:convert';

import 'net_config.dart';

/// Wire message kinds. Every frame is a JSON object
/// `{"v":"ck3","t":"<type>","d":{...}}` sent newline-delimited over TCP or as a
/// single datagram over UDP (discovery).
enum NetMessageType {
  hello, // client -> host: join request (name + character)
  welcome, // host -> client: accepted, carries your player id
  deny, // host -> client: room full / bad version
  lobby, // host -> everyone: authoritative lobby roster
  ready, // client -> host: toggle ready
  start, // host -> everyone: match begins (level id + roster)
  input, // client -> host: one input frame
  snapshot, // host -> everyone: authoritative world snapshot
  finish, // host -> everyone: match ended (score + stars)
  leave, // either direction: player left
  beacon, // host -> LAN: room advertisement (UDP)
}

class NetMessage {
  NetMessage(this.type, this.data);

  final NetMessageType type;
  final Map<String, dynamic> data;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'v': kNetProtocolVersion,
        't': type.name,
        'd': data,
      };

  String encode() => jsonEncode(toJson());

  static NetMessage? decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      if (decoded['v'] != kNetProtocolVersion) return null;
      final typeName = decoded['t'];
      final type = NetMessageType.values
          .where((t) => t.name == typeName)
          .cast<NetMessageType?>()
          .firstWhere((t) => true, orElse: () => null);
      if (type == null) return null;
      final data = decoded['d'];
      return NetMessage(
        type,
        data is Map ? data.cast<String, dynamic>() : <String, dynamic>{},
      );
    } catch (_) {
      return null;
    }
  }
}

/// One player in the lobby, as seen by every device.
class LobbyPlayer {
  const LobbyPlayer({
    required this.id,
    required this.name,
    required this.character,
    this.ready = false,
    this.isHost = false,
  });

  final int id;
  final String name;
  final String character;
  final bool ready;
  final bool isHost;

  LobbyPlayer copyWith({String? character, bool? ready}) => LobbyPlayer(
        id: id,
        name: name,
        character: character ?? this.character,
        ready: ready ?? this.ready,
        isHost: isHost,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'character': character,
        'ready': ready,
        'host': isHost,
      };

  factory LobbyPlayer.fromJson(Map<String, dynamic> json) => LobbyPlayer(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String? ?? 'Player',
        character: json['character'] as String? ?? 'cat',
        ready: json['ready'] as bool? ?? false,
        isHost: json['host'] as bool? ?? false,
      );
}

/// Full lobby state, owned and broadcast by the host.
class LobbyState {
  const LobbyState({
    required this.roomName,
    required this.players,
    this.started = false,
    this.levelId,
    this.matchConfig,
    this.revision = 0,
  });

  final String roomName;
  final List<LobbyPlayer> players;
  final bool started;
  final String? levelId;
  final Map<String, dynamic>? matchConfig;
  final int revision;

  int get count => players.length;
  int get maxPlayers => kMaxPlayers;
  bool get isFull => count >= kMaxPlayers;

  LobbyPlayer? playerById(int id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Host may start once at least one guest is present and every guest is
  /// ready. (A solo host can also start to test the level.)
  bool get canStart {
    if (count < 2) return true;
    return players.where((p) => !p.isHost).every((p) => p.ready);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'room': roomName,
        'started': started,
        'level': levelId,
        'config': matchConfig,
        'revision': revision,
        'players': players.map((p) => p.toJson()).toList(growable: false),
      };

  factory LobbyState.fromJson(Map<String, dynamic> json) {
    final raw = (json['players'] as List?) ?? const [];
    return LobbyState(
      roomName: json['room'] as String? ?? 'Room',
      started: json['started'] as bool? ?? false,
      levelId: json['level'] as String?,
      matchConfig: (json['config'] as Map?)?.cast<String, dynamic>(),
      revision: (json['revision'] as num?)?.toInt() ?? 0,
      players: raw
          .whereType<Map>()
          .map((m) => LobbyPlayer.fromJson(m.cast<String, dynamic>()))
          .toList(growable: false),
    );
  }
}

/// A room discovered on the LAN via UDP beacon.
class RoomInfo {
  const RoomInfo({
    required this.roomName,
    required this.hostAddress,
    required this.playerCount,
    required this.maxPlayers,
    this.port = kGamePort,
    this.hostName = '',
  });

  final String roomName;
  final String hostAddress;
  final int playerCount;
  final int maxPlayers;
  final int port;
  final String hostName;

  bool get isFull => playerCount >= maxPlayers;

  String get key => '$hostAddress:$port';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'room': roomName,
        'host': hostName,
        'count': playerCount,
        'max': maxPlayers,
        'port': port,
      };

  factory RoomInfo.fromJson(Map<String, dynamic> json, String address) =>
      RoomInfo(
        roomName: json['room'] as String? ?? 'Room',
        hostAddress: address,
        hostName: json['host'] as String? ?? '',
        playerCount: (json['count'] as num?)?.toInt() ?? 0,
        maxPlayers: (json['max'] as num?)?.toInt() ?? kMaxPlayers,
        port: (json['port'] as num?)?.toInt() ?? kGamePort,
      );
}

/// A single player's network-visible state inside a snapshot.
class PlayerSnapshot {
  const PlayerSnapshot({
    required this.id,
    required this.x,
    required this.y,
    required this.facingX,
    required this.facingY,
    required this.moving,
    required this.sprinting,
    this.held,
    this.movementDirection,
  });

  final int id;
  final double x;
  final double y;
  final double facingX;
  final double facingY;
  final bool moving;
  final bool sprinting;
  final String? held;
  final String? movementDirection;

  List<dynamic> toJson() => <dynamic>[
        id,
        _round(x),
        _round(y),
        facingX,
        facingY,
        moving ? 1 : 0,
        sprinting ? 1 : 0,
        held,
        if (movementDirection != null) movementDirection,
      ];

  factory PlayerSnapshot.fromJson(List<dynamic> j) => PlayerSnapshot(
        id: (j[0] as num).toInt(),
        x: (j[1] as num).toDouble(),
        y: (j[2] as num).toDouble(),
        facingX: (j[3] as num).toDouble(),
        facingY: (j[4] as num).toDouble(),
        moving: (j[5] as num) != 0,
        sprinting: (j[6] as num) != 0,
        held: j[7] as String?,
        movementDirection: j.length > 8 ? j[8] as String? : null,
      );
}

/// A station's item + progress inside a snapshot.
class StationSnapshot {
  const StationSnapshot({
    required this.index,
    this.item,
    this.progress = 0,
    this.cooking = false,
    this.effect,
  });

  final int index;
  final String? item;
  final double progress;
  final bool cooking;
  final String? effect;

  List<dynamic> toJson() => <dynamic>[
        index,
        item,
        _round(progress),
        cooking ? 1 : 0,
        if (effect != null) effect,
      ];

  factory StationSnapshot.fromJson(List<dynamic> j) => StationSnapshot(
        index: (j[0] as num).toInt(),
        item: j[1] as String?,
        progress: (j[2] as num?)?.toDouble() ?? 0,
        cooking: ((j[3] as num?) ?? 0) != 0,
        effect: j.length > 4 ? j[4] as String? : null,
      );
}

/// One pending order for the HUD and customer preview.
class OrderSnapshot {
  const OrderSnapshot({
    required this.label,
    required this.icons,
    required this.fraction,
    this.id = 0,
    this.initialPatience = 0,
    this.dishSprite,
  });

  final String label;
  final List<String> icons;
  final double fraction;
  final int id;
  final double initialPatience;
  final String? dishSprite;

  List<dynamic> toJson() => <dynamic>[
        label,
        icons,
        _round(fraction),
        id,
        initialPatience,
        if (dishSprite != null) dishSprite,
      ];

  factory OrderSnapshot.fromJson(List<dynamic> j) => OrderSnapshot(
        label: j[0] as String? ?? '',
        icons: ((j[1] as List?) ?? const []).cast<String>(),
        fraction: (j[2] as num?)?.toDouble() ?? 0,
        id: j.length > 3 ? (j[3] as num).toInt() : 0,
        initialPatience: j.length > 4 ? (j[4] as num).toDouble() : 0,
        dishSprite: j.length > 5 ? j[5] as String? : null,
      );
}

/// A successful handoff to a specific customer at a serving station.
class DeliverySnapshot {
  const DeliverySnapshot({
    required this.sequence,
    required this.orderId,
    required this.stationIndex,
    required this.dishSprite,
    required this.servedAt,
  });

  final int sequence;
  final int orderId;
  final int stationIndex;
  final String dishSprite;
  final double servedAt;

  List<dynamic> toJson() =>
      [sequence, orderId, stationIndex, dishSprite, _round(servedAt)];

  factory DeliverySnapshot.fromJson(List<dynamic> j) => DeliverySnapshot(
        sequence: (j[0] as num).toInt(),
        orderId: (j[1] as num).toInt(),
        stationIndex: (j[2] as num).toInt(),
        dishSprite: j[3] as String,
        servedAt: (j[4] as num).toDouble(),
      );
}

class FloorItemSnapshot {
  const FloorItemSnapshot(
      {required this.x, required this.y, required this.item});
  final int x;
  final int y;
  final String item;
  List<dynamic> toJson() => [x, y, item];
  factory FloorItemSnapshot.fromJson(List<dynamic> value) => FloorItemSnapshot(
      x: (value[0] as num).toInt(),
      y: (value[1] as num).toInt(),
      item: value[2] as String);
}

/// Host-authoritative world state, sent to every client ~15x per second.
class GameSnapshot {
  const GameSnapshot({
    required this.elapsed,
    required this.score,
    required this.combo,
    required this.multiplier,
    required this.message,
    required this.players,
    required this.stations,
    required this.fireTiles,
    required this.orders,
    this.completedDishes = 0,
    this.missedOrders = 0,
    this.plateState = const {},
    this.floorItems = const [],
    this.deliveries = const [],
  });

  final int completedDishes;
  final int missedOrders;
  final Map<String, dynamic> plateState;
  final List<FloorItemSnapshot> floorItems;
  final double elapsed;
  final int score;
  final int combo;
  final double multiplier;
  final String message;
  final List<PlayerSnapshot> players;
  final List<StationSnapshot> stations;
  final List<int> fireTiles;
  final List<OrderSnapshot> orders;
  final List<DeliverySnapshot> deliveries;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'completed': completedDishes,
        'missed': missedOrders,
        'plates': plateState,
        'floor': floorItems.map((item) => item.toJson()).toList(),
        'e': _round(elapsed),
        's': score,
        'c': combo,
        'm': _round(multiplier),
        'msg': message,
        'p': players.map((p) => p.toJson()).toList(growable: false),
        'st': stations.map((s) => s.toJson()).toList(growable: false),
        'f': fireTiles,
        'o': orders.map((o) => o.toJson()).toList(growable: false),
        if (deliveries.isNotEmpty)
          'served': deliveries.map((d) => d.toJson()).toList(growable: false),
      };

  factory GameSnapshot.fromJson(Map<String, dynamic> j) => GameSnapshot(
        completedDishes: (j['completed'] as num?)?.toInt() ?? 0,
        missedOrders: (j['missed'] as num?)?.toInt() ?? 0,
        plateState: (j['plates'] as Map?)?.cast<String, dynamic>() ?? const {},
        floorItems: ((j['floor'] as List?) ?? const [])
            .map((v) => FloorItemSnapshot.fromJson(v as List<dynamic>))
            .toList(),
        elapsed: (j['e'] as num?)?.toDouble() ?? 0,
        score: (j['s'] as num?)?.toInt() ?? 0,
        combo: (j['c'] as num?)?.toInt() ?? 0,
        multiplier: (j['m'] as num?)?.toDouble() ?? 1,
        message: j['msg'] as String? ?? '',
        players: ((j['p'] as List?) ?? const [])
            .map((e) => PlayerSnapshot.fromJson(e as List<dynamic>))
            .toList(growable: false),
        stations: ((j['st'] as List?) ?? const [])
            .map((e) => StationSnapshot.fromJson(e as List<dynamic>))
            .toList(growable: false),
        fireTiles: ((j['f'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        orders: ((j['o'] as List?) ?? const [])
            .map((e) => OrderSnapshot.fromJson(e as List<dynamic>))
            .toList(growable: false),
        deliveries: ((j['served'] as List?) ?? const [])
            .map((e) => DeliverySnapshot.fromJson(e as List<dynamic>))
            .toList(growable: false),
      );
}

/// One frame of a player's input, produced locally and consumed by the host.
class InputFrame {
  InputFrame({
    this.moveX = 0,
    this.moveY = 0,
    this.analog = 1,
    this.sprint = false,
    this.interactHeld = false,
    this.interactPressed = false,
    this.throwPressed = false,
    this.dominantAxis = -1,
  });

  static InputFrame idle() => InputFrame();

  double moveX;
  double moveY;

  /// 0..1 movement magnitude (analog stick); 1 for keyboard.
  double analog;
  bool sprint;
  bool interactHeld;
  bool interactPressed;
  bool throwPressed;

  /// Which axis wins when moving diagonally: -1 auto, 0 = X, 1 = Y.
  int dominantAxis;

  bool get isMoving => moveX != 0 || moveY != 0;

  void clearPressed() {
    interactPressed = false;
    throwPressed = false;
  }

  InputFrame copy() => InputFrame(
        moveX: moveX,
        moveY: moveY,
        analog: analog,
        sprint: sprint,
        interactHeld: interactHeld,
        interactPressed: interactPressed,
        throwPressed: throwPressed,
        dominantAxis: dominantAxis,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'x': _round(moveX),
        'y': _round(moveY),
        'a': _round(analog),
        'sp': sprint ? 1 : 0,
        'ih': interactHeld ? 1 : 0,
        'ip': interactPressed ? 1 : 0,
        'tp': throwPressed ? 1 : 0,
        'ax': dominantAxis,
      };

  factory InputFrame.fromJson(Map<String, dynamic> j) => InputFrame(
        moveX: (j['x'] as num?)?.toDouble() ?? 0,
        moveY: (j['y'] as num?)?.toDouble() ?? 0,
        analog: (j['a'] as num?)?.toDouble() ?? 1,
        sprint: ((j['sp'] as num?) ?? 0) != 0,
        interactHeld: ((j['ih'] as num?) ?? 0) != 0,
        interactPressed: ((j['ip'] as num?) ?? 0) != 0,
        throwPressed: ((j['tp'] as num?) ?? 0) != 0,
        dominantAxis: (j['ax'] as num?)?.toInt() ?? -1,
      );
}

double _round(double v) => (v * 100).roundToDouble() / 100;

/// Final match outcome broadcast by the host.
class MatchFinish {
  const MatchFinish(
      {required this.score,
      required this.stars,
      this.completedDishes = 0,
      this.missedOrders = 0,
      this.matchConfig,
      this.runId,
      this.practice = false});
  final int score;
  final int stars;
  final int completedDishes;
  final int missedOrders;
  final Map<String, dynamic>? matchConfig;
  final String? runId;
  final bool practice;
  Map<String, dynamic> toJson() => {
        's': score,
        'r': stars,
        'completed': completedDishes,
        'missed': missedOrders,
        'config': matchConfig,
        'runId': runId,
        'practice': practice
      };
  factory MatchFinish.fromJson(Map<String, dynamic> j) => MatchFinish(
      score: (j['s'] as num?)?.toInt() ?? 0,
      stars: (j['r'] as num?)?.toInt() ?? 0,
      completedDishes: (j['completed'] as num?)?.toInt() ?? 0,
      missedOrders: (j['missed'] as num?)?.toInt() ?? 0,
      matchConfig: (j['config'] as Map?)?.cast<String, dynamic>(),
      runId: j['runId'] as String?,
      practice: j['practice'] as bool? ?? false);
}
