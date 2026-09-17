import 'package:flutter/foundation.dart';

import 'net_config.dart';
import '../game/systems/match_balance.dart';
import 'network_bridge.dart';
import 'protocol.dart';

/// Web fallback for [HostSession]. Opening a room requires raw sockets, so
/// every entry point reports the feature as unsupported.
class HostSession implements NetworkBridge {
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

  final ValueNotifier<LobbyState> lobby = ValueNotifier<LobbyState>(
      const LobbyState(roomName: '', players: <LobbyPlayer>[]));

  int? get boundPort => null;

  Future<void> get bound => Future<void>.error(
      UnsupportedError('Multiplayer is unavailable on web.'));

  @override
  bool get isHost => true;

  @override
  int get localPlayerId => 0;

  @override
  List<LobbyPlayer> get roster => lobby.value.players;

  @override
  int get playerCount => roster.length;

  Future<void> start() =>
      throw UnsupportedError('Multiplayer is unavailable on web.');

  void configureMatch(String levelId,
      {GameDifficulty difficulty = GameDifficulty.normal}) {}

  void startMatch(String levelId,
          {GameDifficulty difficulty = GameDifficulty.normal}) =>
      throw UnsupportedError('Multiplayer is unavailable on web.');

  Future<void> returnToLobby() async {}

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
  ValueListenable<MatchFinish?>? get finishSignal => null;

  @override
  Future<void> dispose() async {
    lobby.dispose();
  }
}
