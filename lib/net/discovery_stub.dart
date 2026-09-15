import 'package:flutter/foundation.dart';

import 'protocol.dart';

/// Web fallback: no raw sockets, so discovery is inert and callers fall back
/// to manual addressing (or the multiplayer button is hidden entirely).
Future<List<String>> localIPv4Addresses() async => const <String>[];

class RoomBeacon {
  RoomBeacon({
    required this.roomName,
    required this.hostName,
    required this.port,
    required this.playerCount,
  });

  final String roomName;
  final String hostName;
  final int port;
  int playerCount;

  Future<void> start() async {}

  Future<void> dispose() async {}
}

class RoomScanner {
  final ValueNotifier<List<RoomInfo>> rooms =
      ValueNotifier<List<RoomInfo>>(const <RoomInfo>[]);

  bool _disposed = false;

  Future<void> start() async {}

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    rooms.dispose();
  }
}
