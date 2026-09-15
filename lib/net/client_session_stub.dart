import 'package:flutter/foundation.dart';

import 'net_config.dart';
import 'network_bridge.dart';
import 'protocol.dart';

/// Web fallback for [ClientSession]. Joining a room requires raw sockets, so
/// connecting always reports the feature as unsupported.
class ClientSession implements NetworkBridge {
  ClientSession({
    required this.playerName,
    this.character,
  });

  final String playerName;
  final String? character;

  final ValueNotifier<LobbyState> lobby = ValueNotifier<LobbyState>(
      const LobbyState(roomName: '', players: <LobbyPlayer>[]));
  final ValueNotifier<MatchFinish?> finished =
      ValueNotifier<MatchFinish?>(null);
  final ValueNotifier<String?> error = ValueNotifier<String?>(null);

  Future<int> get welcomed =>
      Future<int>.error(UnsupportedError('Multiplayer is unavailable on web.'));

  Future<void> connect(String host, {int port = kGamePort}) =>
      throw UnsupportedError('Multiplayer is unavailable on web.');

  void setReady(bool ready) {}

  @override
  bool get isHost => false;

  @override
  int get localPlayerId => -1;

  @override
  List<LobbyPlayer> get roster => lobby.value.players;

  @override
  int get playerCount => roster.length;

  @override
  InputFrame? remoteInput(int id) => null;

  @override
  void sendLocalInput(InputFrame frame) {}

  @override
  void publishSnapshot(GameSnapshot snapshot) {}

  @override
  GameSnapshot? latestSnapshot() => null;

  @override
  String? get startedLevelId => null;

  @override
  void reportFinished({required int score, required int stars}) {}

  @override
  ValueListenable<MatchFinish?>? get finishSignal => finished;

  @override
  Future<void> dispose() async {
    lobby.dispose();
    finished.dispose();
    error.dispose();
  }
}
