/// Shared networking constants for the LAN / mobile-hotspot multiplayer mode.
///
/// The model follows the classic "Mini Militia" style party flow: one device
/// opens a room (a WiFi hotspot or shared LAN), the others join it and the
/// host runs the authoritative match. A room holds [kMaxPlayers] players
/// including the host.
library;

/// Bumped whenever the wire format changes incompatibly.
const String kNetProtocolVersion = 'ck1';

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
String characterForSlot(int slot) =>
    kCharacterIds[slot % kCharacterIds.length];
