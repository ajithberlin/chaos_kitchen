import 'package:flutter/foundation.dart';

import 'protocol.dart';

/// The narrow surface the game uses to talk to the network, so
/// `ChaosKitchenGame` does not care whether it is the host or a client.
abstract class NetworkBridge {
  /// True on the authoritative host.
  bool get isHost;

  /// Lobby id of the player this device controls.
  int get localPlayerId;

  /// Every player in the match, host included.
  List<LobbyPlayer> get roster;

  int get playerCount => roster.length;

  /// Host only: newest input from remote player [id]. One-shot press flags are
  /// consumed by this call, so a press applies on exactly one host frame.
  InputFrame? remoteInput(int id);

  /// Client only: forward the local input frame to the host.
  void sendLocalInput(InputFrame frame);

  /// Host only: broadcast the authoritative world snapshot.
  void publishSnapshot(GameSnapshot snapshot);

  /// Client only: most recent snapshot received, or null.
  GameSnapshot? latestSnapshot();

  /// Client only: the level the host started.
  String? get startedLevelId;

  /// Host only: tell clients the match is over.
  void reportFinished({required int score, required int stars});

  /// Client only: fires when the host reports the match is over.
  ValueListenable<MatchFinish?>? get finishSignal;

  Future<void> dispose();
}

/// Optional ck3 capabilities keep older in-process bridge fakes compatible.
abstract interface class MatchNetworkBridge {
  Map<String, dynamic>? get matchConfig;
  String? get runId;
  bool get practice;
  Set<int> get disconnectedPlayerIds;
  ValueListenable<String?>? get connectionError;
  void reportOutcome(MatchFinish outcome);
}

extension MatchNetworkCapabilities on NetworkBridge {
  MatchNetworkBridge? get _match =>
      this is MatchNetworkBridge ? this as MatchNetworkBridge : null;
  Map<String, dynamic>? get matchConfig => _match?.matchConfig;
  String? get runId => _match?.runId;
  bool get practice => _match?.practice ?? false;
  Set<int> get disconnectedPlayerIds =>
      _match?.disconnectedPlayerIds ?? const {};
  ValueListenable<String?>? get connectionError => _match?.connectionError;
  void reportOutcome(MatchFinish outcome) {
    final match = _match;
    if (match != null) {
      match.reportOutcome(outcome);
    } else {
      reportFinished(score: outcome.score, stars: outcome.stars);
    }
  }
}
