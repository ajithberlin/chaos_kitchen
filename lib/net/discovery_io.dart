import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'net_config.dart';
import 'protocol.dart';

/// Local IPv4 addresses of this device, used to show the host "join address"
/// and to aim subnet-directed discovery broadcasts.
Future<List<String>> localIPv4Addresses() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    final out = <String>[];
    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        out.add(addr.address);
      }
    }
    // Prefer the address a guest is most likely able to reach: the phone
    // hotspot (192.168.43.x) first, then ordinary private LAN ranges.
    out.sort((a, b) => _addressScore(b).compareTo(_addressScore(a)));
    return out;
  } catch (_) {
    return const <String>[];
  }
}

int _addressScore(String address) {
  final parts = address.split('.').map(int.tryParse).toList();
  if (parts.length != 4 || parts.any((p) => p == null)) return 0;
  final a = parts[0]!;
  final b = parts[1]!;
  if (a == 192 && b == 168) {
    return address.startsWith('192.168.43.') ? 100 : 90;
  }
  if (a == 10) return 80;
  if (a == 172 && b >= 16 && b <= 31) return 70;
  if (a == 169 && b == 254) return 10; // link-local, rarely useful
  return 50;
}

/// Best-effort broadcast targets: the global broadcast address plus the
/// subnet-directed broadcast of every non-loopback interface.
Future<List<InternetAddress>> _broadcastTargets() async {
  final targets = <InternetAddress>[InternetAddress('255.255.255.255')];
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        final parts = addr.address.split('.');
        if (parts.length == 4) {
          targets
              .add(InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'));
        }
      }
    }
  } catch (_) {
    // Ignore: the global broadcast target is still attempted.
  }
  return targets;
}

/// Host side: periodically broadcasts this room on the LAN so joiners can
/// find it without typing an IP (Mini Militia "open hotspot" flow).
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

  /// Live player count, refreshed by the host before each beacon.
  int playerCount;

  RawDatagramSocket? _socket;
  Timer? _timer;
  bool _disposed = false;

  Future<void> start() async {
    if (_socket != null || _disposed) return;
    try {
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      _socket = socket;
      _timer = Timer.periodic(kBeaconInterval, (_) => _send());
      _send();
    } catch (_) {
      // No network available: discovery silently stays off.
    }
  }

  Future<void> _send() async {
    final socket = _socket;
    if (socket == null) return;
    final payload = NetMessage(NetMessageType.beacon, <String, dynamic>{
      'room': roomName,
      'host': hostName,
      'count': playerCount,
      'max': kMaxPlayers,
      'port': port,
    }).encode();
    final bytes = payload.codeUnits;
    final targets = await _broadcastTargets();
    for (final target in targets) {
      try {
        socket.send(bytes, target, kDiscoveryPort);
      } catch (_) {
        // Ignore individual send failures.
      }
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
  }
}

/// Client side: listens for room beacons and exposes a live, de-duplicated
/// list of rooms on the LAN.
class RoomScanner {
  final ValueNotifier<List<RoomInfo>> rooms =
      ValueNotifier<List<RoomInfo>>(const <RoomInfo>[]);

  RawDatagramSocket? _socket;
  Timer? _pruneTimer;
  bool _disposed = false;
  final Map<String, _StampedRoom> _seen = <String, _StampedRoom>{};

  Future<void> start() async {
    if (_socket != null || _disposed) return;
    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        kDiscoveryPort,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;
        _onDatagram(datagram);
      });
      _socket = socket;
      _pruneTimer = Timer.periodic(kRoomStaleAfter, (_) => _prune());
    } catch (_) {
      // Discovery unavailable (e.g. web): callers fall back to manual IP.
    }
  }

  void _onDatagram(Datagram datagram) {
    final message = NetMessage.decode(String.fromCharCodes(datagram.data));
    if (message == null || message.type != NetMessageType.beacon) return;
    final room = RoomInfo.fromJson(message.data, datagram.address.address);
    _seen[room.key] = _StampedRoom(room, DateTime.now());
    _emit();
  }

  void _prune() {
    final now = DateTime.now();
    _seen.removeWhere(
      (_, stamped) => now.difference(stamped.at) > kRoomStaleAfter,
    );
    _emit();
  }

  void _emit() {
    final list = _seen.values.map((s) => s.room).toList()
      ..sort((a, b) => a.roomName.compareTo(b.roomName));
    rooms.value = list;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _pruneTimer?.cancel();
    _pruneTimer = null;
    _socket?.close();
    _socket = null;
    _seen.clear();
    rooms.value = const <RoomInfo>[];
    rooms.dispose();
  }
}

class _StampedRoom {
  _StampedRoom(this.room, this.at);
  final RoomInfo room;
  final DateTime at;
}
