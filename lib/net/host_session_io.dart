import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../game/systems/match_balance.dart';

import 'package:flutter/foundation.dart';

import '../game/registry/content_database.dart';
import 'discovery.dart';
import 'net_config.dart';
import 'network_bridge.dart';
import 'protocol.dart';

/// Authoritative host for one room. Owns the TCP server, the six-slot lobby
/// and the input/roster state the game reads every frame.
class HostSession implements NetworkBridge, MatchNetworkBridge {
  HostSession({
    required this.roomName,
    required this.hostName,
    required this.hostCharacter,
    this.port = kGamePort,
  });

  final String roomName;
  final String hostName;
  final String hostCharacter;
  final int port;

  /// Live lobby state for the UI.
  final ValueNotifier<LobbyState> lobby = ValueNotifier<LobbyState>(
      const LobbyState(roomName: '', players: <LobbyPlayer>[]));

  /// Resolves once the server socket is bound (or throws).
  final Completer<void> _bound = Completer<void>();

  ServerSocket? _server;
  RoomBeacon? _beacon;

  final Map<int, Socket> _clients = <int, Socket>{};
  final Map<int, String> _buffers = <int, String>{};
  final Map<int, InputFrame> _remoteInputs = <int, InputFrame>{};
  final Map<int, String> _names = <int, String>{};
  final List<LobbyPlayer> _lobbyPlayers = <LobbyPlayer>[];

  Map<String, dynamic>? _matchConfig;
  String? _runId;
  List<LobbyPlayer>? _frozenRoster;
  final Set<int> _disconnected = {};
  String? _selectedLevel;
  GameDifficulty _difficulty = GameDifficulty.normal;
  int _revision = 0;
  @override
  Map<String, dynamic>? get matchConfig => _matchConfig;
  @override
  String? get runId => _runId;
  @override
  bool get practice => _disconnected.isNotEmpty;
  @override
  Set<int> get disconnectedPlayerIds => Set.unmodifiable(_disconnected);
  @override
  ValueListenable<String?>? get connectionError => null;
  int _nextId = 1;
  bool _disposed = false;

  Future<void> get bound => _bound.future;

  /// The actual TCP port once bound (useful when [port] was 0).
  int? get boundPort => _server?.port;

  @override
  bool get isHost => true;

  @override
  int get localPlayerId => 0;

  @override
  List<LobbyPlayer> get roster => _frozenRoster ?? lobby.value.players;

  @override
  int get playerCount => roster.length;

  /// Guests currently connected (host excluded).
  int get guestCount => _clients.length;

  /// Start listening, then advertise the room on the LAN.
  Future<void> start() async {
    try {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    } catch (error) {
      if (!_bound.isCompleted) _bound.completeError(error);
      rethrow;
    }

    _lobbyPlayers.add(
      LobbyPlayer(
        id: 0,
        name: hostName,
        character: hostCharacter,
        isHost: true,
        ready: true,
      ),
    );
    _publishLobby();

    _server!.listen(_onClient, onError: (_) {});

    _beacon = RoomBeacon(
      roomName: roomName,
      hostName: hostName,
      port: port,
      playerCount: 1,
    );
    await _beacon!.start();

    if (!_bound.isCompleted) _bound.complete();
  }

  void _onClient(Socket socket) {
    if (_disposed) {
      socket.destroy();
      return;
    }
    final id = _nextId++;
    _clients[id] = socket;
    _buffers[id] = '';
    socket.setOption(SocketOption.tcpNoDelay, true);

    socket.listen(
      (data) {
        final buffer =
            (_buffers[id] ?? '') + utf8.decode(data, allowMalformed: true);
        final lines = buffer.split('\n');
        _buffers[id] = lines.removeLast();
        for (final line in lines) {
          if (line.trim().isEmpty) continue;
          final message = NetMessage.decode(line);
          if (message != null) _onMessage(id, message);
        }
      },
      onError: (_) => _dropClient(id),
      onDone: () => _dropClient(id),
      cancelOnError: true,
    );
  }

  void _onMessage(int id, NetMessage message) {
    if (_disposed) return;
    switch (message.type) {
      case NetMessageType.hello:
        _onHello(id, message);
        break;
      case NetMessageType.ready:
        _onReady(id, message);
        break;
      case NetMessageType.input:
        if (_frozenRoster != null && _lobbyPlayers.any((p) => p.id == id)) {
          _remoteInputs[id] = InputFrame.fromJson(message.data);
        }
        break;
      case NetMessageType.leave:
        _dropClient(id);
        break;
      default:
        break;
    }
  }

  void _onHello(int id, NetMessage message) {
    if (_disposed) return;
    if (_lobbyPlayers.any((p) => p.id == id)) return;
    final peerHash = message.data['contentHash'] as String? ?? '';
    final localHash = ContentDatabase.instance?.contentHash ?? '';
    if (_frozenRoster != null || peerHash != localHash) {
      _sendTo(
          id,
          NetMessage(NetMessageType.deny, {
            'reason': _frozenRoster != null
                ? 'Match already started'
                : 'Content mismatch with host',
          }));
      _clients[id]?.flush().whenComplete(() => _dropClient(id));
      return;
    }
    if (_lobbyPlayers.length >= kMaxPlayers) {
      _sendTo(
          id,
          NetMessage(NetMessageType.deny, <String, dynamic>{
            'reason': 'Room full',
          }));
      _clients[id]?.flush().whenComplete(() => _dropClient(id));
      return;
    }

    final name = (message.data['name'] as String?)?.trim();
    final requestedCharacter = message.data['character'] as String?;
    final character = requestedCharacter != null &&
            kCharacterIds.contains(requestedCharacter)
        ? requestedCharacter
        : characterForSlot(_lobbyPlayers.length);
    _names[id] = (name == null || name.isEmpty) ? 'Player $id' : name;

    _lobbyPlayers.add(
      LobbyPlayer(
        id: id,
        name: _names[id]!,
        character: character,
      ),
    );

    _resetReady();
    _sendTo(
        id,
        NetMessage(NetMessageType.welcome, <String, dynamic>{
          'id': id,
          'room': roomName,
          'max': kMaxPlayers,
        }));
    _publishLobby();
  }

  void _onReady(int id, NetMessage message) {
    final index = _lobbyPlayers.indexWhere((p) => p.id == id);
    if (index < 0 ||
        _frozenRoster != null ||
        message.data['revision'] != _revision) {
      return;
    }
    _lobbyPlayers[index] = _lobbyPlayers[index].copyWith(
      ready: message.data['ready'] as bool? ?? true,
    );
    _publishLobby();
  }

  void _dropClient(int id) {
    final socket = _clients.remove(id);
    socket?.destroy();
    _buffers.remove(id);
    _remoteInputs.remove(id);
    _names.remove(id);
    final removed = _lobbyPlayers.indexWhere((p) => p.id == id);
    if (removed >= 0) {
      if (_frozenRoster != null) _disconnected.add(id);
      _lobbyPlayers.removeAt(removed);
      if (_frozenRoster == null) _resetReady();
      _publishLobby();
    }
  }

  void _publishLobby() {
    if (_disposed) return;
    final state = LobbyState(
      roomName: roomName,
      players: List<LobbyPlayer>.unmodifiable(_lobbyPlayers),
      started: lobby.value.started,
      levelId: _selectedLevel,
      matchConfig: _matchConfig,
      revision: _revision,
    );
    lobby.value = state;
    _beacon?.playerCount = _lobbyPlayers.length;
    _broadcast(NetMessage(NetMessageType.lobby, state.toJson()));
  }

  /// Host presses START: freeze the roster and tell everyone which level.
  void _resetReady() {
    _revision++;
    for (var i = 0; i < _lobbyPlayers.length; i++) {
      _lobbyPlayers[i] =
          _lobbyPlayers[i].copyWith(ready: _lobbyPlayers[i].isHost);
    }
    _resolvePreview();
  }

  void _resolvePreview() {
    final level = ContentDatabase.instance?.levels.maybe(_selectedLevel ?? '');
    if (level != null) {
      _matchConfig = MatchBalanceResolver.resolve(
              level: level,
              playerCount: _lobbyPlayers.length,
              difficulty: _difficulty)
          .toJson();
    }
  }

  void configureMatch(String levelId,
      {GameDifficulty difficulty = GameDifficulty.normal}) {
    if (_frozenRoster != null) return;
    if (_selectedLevel == levelId && _difficulty == difficulty) return;
    _selectedLevel = levelId;
    _difficulty = difficulty;
    _resetReady();
    _publishLobby();
  }

  void startMatch(String levelId,
      {GameDifficulty difficulty = GameDifficulty.normal}) {
    if (_frozenRoster != null) return;
    if (_selectedLevel != null &&
        (_selectedLevel != levelId || _difficulty != difficulty)) {
      configureMatch(levelId, difficulty: difficulty);
      return;
    }
    if (!lobby.value.canStart) {
      throw StateError('Every guest must accept the configuration');
    }
    _selectedLevel = levelId;
    _difficulty = difficulty;
    _resolvePreview();
    final seed = Random.secure().nextInt(1 << 31);
    final level = ContentDatabase.instance?.levels.maybe(levelId);
    if (level != null) {
      _matchConfig = MatchBalanceResolver.resolve(
              level: level,
              playerCount: _lobbyPlayers.length,
              difficulty: difficulty,
              seed: seed)
          .toJson();
    }
    _runId = '${DateTime.now().microsecondsSinceEpoch}-$seed';
    _frozenRoster = List.unmodifiable(_lobbyPlayers);
    final state = LobbyState(
        roomName: roomName,
        players: _frozenRoster!,
        started: true,
        levelId: levelId,
        matchConfig: _matchConfig,
        revision: _revision);
    lobby.value = state;
    _beacon?.dispose();
    _beacon = null;
    _broadcast(NetMessage(NetMessageType.start, {
      'level': levelId,
      'lobby': state.toJson(),
      'config': _matchConfig,
      'runId': _runId,
      'contentHash': ContentDatabase.instance?.contentHash ?? '',
    }));
  }

  Future<void> returnToLobby() async {
    if (_disposed) return;
    _frozenRoster = null;
    _disconnected.clear();
    _remoteInputs.clear();
    _reportedFinish = false;
    _runId = null;
    _resetReady();
    lobby.value = LobbyState(
        roomName: roomName,
        players: List.unmodifiable(_lobbyPlayers),
        levelId: _selectedLevel,
        matchConfig: _matchConfig,
        revision: _revision);
    _publishLobby();
    if (_beacon == null) {
      _beacon = RoomBeacon(
          roomName: roomName,
          hostName: hostName,
          port: boundPort ?? port,
          playerCount: _lobbyPlayers.length);
      await _beacon!.start();
    }
  }

  /// Returns the newest input from player [id]. One-shot press flags are
  /// consumed so a single press is never applied on two host frames.
  @override
  InputFrame? remoteInput(int id) {
    final frame = _remoteInputs[id];
    if (frame == null) return null;
    final copy = frame.copy();
    frame.clearPressed();
    return copy;
  }

  @override
  void sendLocalInput(InputFrame frame) {
    // The host reads its own input directly; nothing to send.
  }

  @override
  void publishSnapshot(GameSnapshot snapshot) {
    _broadcast(NetMessage(NetMessageType.snapshot, snapshot.toJson()));
  }

  @override
  GameSnapshot? latestSnapshot() => null;

  @override
  String? get startedLevelId => lobby.value.levelId;

  @override
  void reportFinished({required int score, required int stars}) {
    reportOutcome(MatchFinish(score: score, stars: stars));
  }

  bool _reportedFinish = false;
  @override
  void reportOutcome(MatchFinish outcome) {
    if (_reportedFinish) return;
    _reportedFinish = true;
    _broadcast(NetMessage(
        NetMessageType.finish,
        MatchFinish(
                score: outcome.score,
                stars: outcome.stars,
                completedDishes: outcome.completedDishes,
                missedOrders: outcome.missedOrders,
                matchConfig: _matchConfig ?? outcome.matchConfig,
                runId: _runId ?? outcome.runId,
                practice: practice || outcome.practice)
            .toJson()));
  }

  @override
  ValueListenable<MatchFinish?>? get finishSignal => null;

  void _sendTo(int id, NetMessage message) {
    final socket = _clients[id];
    if (socket == null) return;
    try {
      socket.write('${message.encode()}\n');
    } catch (_) {
      _dropClient(id);
    }
  }

  void _broadcast(NetMessage message) {
    if (_clients.isEmpty) return;
    final line = '${message.encode()}\n';
    for (final id in List<int>.of(_clients.keys)) {
      final socket = _clients[id];
      if (socket == null) continue;
      try {
        socket.write(line);
      } catch (_) {
        _dropClient(id);
      }
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _beacon?.dispose();
    _beacon = null;
    for (final socket in List<Socket>.of(_clients.values)) {
      socket.destroy();
    }
    _clients.clear();
    _remoteInputs.clear();
    await _server?.close();
    _server = null;
    lobby.dispose();
  }
}
