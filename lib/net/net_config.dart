/// Shared networking constants for the LAN / mobile-hotspot multiplayer mode.
///
/// The model follows the classic "Mini Militia" style party flow: one device
/// opens a room (a WiFi hotspot or shared LAN), the others join it and the
/// host runs the authoritative match. A room holds [kMaxPlayers] players
/// including the host.
library;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Multiplayer needs raw TCP sockets and LAN discovery, which the web platform
/// does not expose. Kept as a pure function so it can be unit-tested.
bool multiplayerSupportedOn({required bool isWeb}) => !isWeb;

/// Whether this build can host or join a room. Web builds hide the entry
/// points instead of offering a mode that can never connect.
bool get isMultiplayerSupported => multiplayerSupportedOn(isWeb: kIsWeb);

/// Bumped whenever the wire format changes incompatibly.
/// ck2: snapshot items carry content item ids (not sprite names) and the
/// `start` message carries the host's content hash.
const String kNetProtocolVersion = 'ck3';

/// Maximum players in one room, host included.
const int kMaxPlayers = 6;

/// TCP port the host listens on for game traffic.
const int kGamePort = 40404;

/// UDP port used for room beacons / discovery broadcasts.
const int kDiscoveryPort = 40405;

/// How often the host advertises its room on the LAN.
const Duration kBeaconInterval = Duration(seconds: 1);

/// How long a discovered room stays in the list without a fresh beacon.
const Duration kRoomStaleAfter = Duration(seconds: 4);

/// Snapshot broadcast rate from the host (Hz).
const double kSnapshotHz = 15;

/// Human-readable character roster, cycled across the six player slots.
const List<String> kCharacterIds = <String>[
  'cat',
  'dog',
  'raccoon',
  'chicken',
];

/// The character a given lobby slot uses.
String characterForSlot(int slot) => kCharacterIds[slot % kCharacterIds.length];

/// Maps a player's preferred avatar to a character the kitchen sprite atlas can
/// actually render. Unsupported avatars (for example the vector-only "human")
/// fall back to the slot's canonical character.
String networkCharacter(String preferred, int slot) =>
    kCharacterIds.contains(preferred) ? preferred : characterForSlot(slot);

/// Deep-link scheme embedded in the host's join QR code.
const String kJoinUriScheme = 'chaoskitchen';

/// Where a guest should connect.
class JoinTarget {
  const JoinTarget(this.address, this.port);

  final String address;
  final int port;

  @override
  String toString() => '$address:$port';
}

/// Payload encoded in the host QR code, e.g. `chaoskitchen://192.168.43.1:40404`.
String encodeJoinTarget(String address, int port) =>
    '$kJoinUriScheme://$address:$port';

/// Parses a scanned QR payload. Accepts `chaoskitchen://ip:port`, `ip:port`
/// and a bare `ip` (falling back to [kGamePort]). Returns null if unusable.
JoinTarget? decodeJoinTarget(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return null;

  final schemeIndex = value.indexOf('://');
  if (schemeIndex >= 0) {
    value = value.substring(schemeIndex + 3);
  }
  value = value.split('/').first.split('?').first.trim();
  if (value.isEmpty) return null;

  final colon = value.lastIndexOf(':');
  if (colon > 0) {
    final host = value.substring(0, colon).trim();
    final port = int.tryParse(value.substring(colon + 1).trim());
    if (host.isNotEmpty && port != null && port > 0 && port <= 65535) {
      return JoinTarget(host, port);
    }
    return null;
  }

  if (RegExp(r'^[0-9A-Za-z_.\-]+$').hasMatch(value)) {
    return JoinTarget(value, kGamePort);
  }
  return null;
}
