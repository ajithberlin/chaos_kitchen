import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../game/registry/content_database.dart';
import 'net_config.dart';
import 'network_bridge.dart';
import 'protocol.dart';

/// A guest device. Connects to a host over the LAN / hotspot, mirrors the
/// host's lobby, streams its input up and renders the host's snapshots.
class ClientSession implements NetworkBridge {
  ClientSession({
    required this.playerName,
    this.character,
  });

  final String playerName;

  /// Preferred character, or null to let the host assign the next free slot.
  final String? character;

  final ValueNotifier<LobbyState> lobby = ValueNotifier<LobbyState>(
      const LobbyState(roomName: '', players: <LobbyPlayer>[]));
  final ValueNotifier<MatchFinish?> finished =
      ValueNotifier<MatchFinish?>(null);
  final ValueNotifier<String?> error = ValueNotifier<String?>(null);

  Socket? _socket;
  String _buffer = '';
  int _myId = -1;
  GameSnapshot? _latest;
  String? _levelId;
  bool _disposed = false;

  /// Resolves with the assigned player id once the host welcomes us.
  final Completer<int> _welcomed = Completer<int>();
  Future<int> get welcomed => _welcomed.future;

  @override
  bool get isHost => false;

  @override
  int get localPlayerId => _myId;

  @override
  List<LobbyPlayer> get roster => lobby.value.players;

  @override
  int get playerCount => roster.length;

  /// Connect and perform the hello/welcome handshake.
  Future<void> connect(String host, {int port = kGamePort}) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 6),
      );
      socket.setOption(SocketOption.tcpNoDelay, true);
      _socket = socket;
      socket.listen(
        _onData,
        onError: (Object e) => _fail('Connection error'),
        onDone: _onDone,
        cancelOnError: true,
      );
      _send(NetMessage(NetMessageType.hello, <String, dynamic>{
        'name': playerName,
        'character': character,
      }));
    } catch (e) {
      _fail('Could not reach host at $host:$port');
      rethrow;
    }
  }

  void _onData(List<int> data) {
    _buffer += utf8.decode(data, allowMalformed: true);
    final lines = _buffer.split('\n');
    _buffer = lines.removeLast();
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final message = NetMessage.decode(line);
      if (message != null) _onMessage(message);
    }
  }

  void _onMessage(NetMessage message) {
    switch (message.type) {
      case NetMessageType.welcome:
        _myId = (message.data['id'] as num).toInt();
        if (!_welcomed.isCompleted) _welcomed.complete(_myId);
        break;
      case NetMessageType.deny:
        _fail(message.data['reason'] as String? ?? 'Join denied');
        break;
      case NetMessageType.lobby:
        lobby.value = LobbyState.fromJson(message.data);
        break;
      case NetMessageType.start:
        // Refuse to play against a host running different content: with
        // data-driven ids a mismatch would desync silently.
        final hostHash = message.data['contentHash'] as String? ?? '';
        final localHash = ContentDatabase.instance?.contentHash ?? '';
        if (hostHash.isNotEmpty && localHash.isNotEmpty
            && hostHash != localHash) {
          _fail('Content mismatch with host (different game data). '
              'Update the game on both devices.');
          break;
        }
        _levelId = message.data['level'] as String?;
        final raw = message.data['lobby'];
        if (raw is Map) {
          lobby.value = LobbyState.fromJson(raw.cast<String, dynamic>());
        }
        break;
      case NetMessageType.snapshot:
        _latest = GameSnapshot.fromJson(message.data);
        break;
      case NetMessageType.finish:
        finished.value = MatchFinish.fromJson(message.data);
        break;
      default:
        break;
    }
  }

  void _onDone() {
    if (!_disposed && !_welcomed.isCompleted) {
      _fail('Host closed the connection');
    }
  }

  void _fail(String reason) {
    if (!_disposed) error.value = reason;
    if (!_welcomed.isCompleted) _welcomed.completeError(reason);
  }

  void setReady(bool ready) {
    _send(NetMessage(NetMessageType.ready, <String, dynamic>{'ready': ready}));
  }

  @override
  void sendLocalInput(InputFrame frame) {
    _send(NetMessage(NetMessageType.input, frame.toJson()));
  }

  @override
  InputFrame? remoteInput(int id) => null;

  @override
  void publishSnapshot(GameSnapshot snapshot) {
    // Clients never author state.
  }

  @override
  GameSnapshot? latestSnapshot() => _latest;

  @override
  String? get startedLevelId => _levelId;

  @override
  void reportFinished({required int score, required int stars}) {
    // Host-authoritative.
  }

  @override
  ValueListenable<MatchFinish?>? get finishSignal => finished;

  void _send(NetMessage message) {
    final socket = _socket;
    if (socket == null) return;
    try {
      socket.write('${message.encode()}\n');
    } catch (_) {
      _fail('Lost connection to host');
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      _send(NetMessage(NetMessageType.leave, <String, dynamic>{}));
      await _socket?.flush();
    } catch (_) {
      // Best effort.
    }
    await _socket?.close();
    _socket = null;
    lobby.dispose();
    finished.dispose();
    error.dispose();
  }
}
