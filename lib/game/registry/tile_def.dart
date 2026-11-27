/// Tile + station-behavior definitions loaded from
/// `assets/content/tiles/*.tiles.json`.
///
/// Pure Dart (no Flutter imports) so the content validator and CLI tools can
/// reuse these types.
library;

/// Looping sprite animation for a tile (conveyor belts etc.). Parsed in
/// Phase A, rendered in Phase B.
class TileAnimation {
  const TileAnimation({required this.frames, required this.fps});

  final List<String> frames;
  final double fps;

  factory TileAnimation.fromJson(Map<String, dynamic> json) => TileAnimation(
        frames: ((json['frames'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
        fps: (json['fps'] as num?)?.toDouble() ?? 8,
      );
}

/// What interacting with a station tile does. Sealed so the game can dispatch
/// exhaustively; new station types are JSON-only as long as they reuse one of
/// these behaviors.
sealed class StationBehavior {
  const StationBehavior();

  factory StationBehavior.fromJson(Map<String, dynamic> json) {
    switch (json['type'] as String? ?? '') {
      case 'dispenser':
        return DispenserBehavior(item: json['item'] as String? ?? '');
      case 'processor':
        final rawProduces =
            (json['produces'] as Map?)?.cast<String, dynamic>() ??
                const <String, dynamic>{};
        return ProcessorBehavior(
          accepts: ((json['accepts'] as List?) ?? const [])
              .map((e) => e.toString())
              .toList(growable: false),
          holdSeconds: (json['holdSeconds'] as num?)?.toDouble() ?? 1,
          effect: json['effect'] as String?,
          produces: rawProduces.map((key, value) => MapEntry(key, '$value')),
          doneSfx: json['doneSfx'] as String?,
          doneMessage: json['doneMessage'] as String?,
        );
      case 'cooker':
        return const CookerBehavior();
      case 'storage':
        return StorageBehavior(
          accepts: ((json['accepts'] as List?) ?? const [])
              .map((e) => e.toString())
              .toList(growable: false),
          capacity: (json['capacity'] as num?)?.toInt() ?? 1,
        );
      case 'serving':
        return const ServingBehavior();
      case 'trash':
        return const TrashBehavior();
      case 'conveyor':
        return ConveyorBehavior(
          dir: json['dir'] as String? ?? 'E',
          speed: (json['speed'] as num?)?.toDouble() ?? 40,
        );
      default:
        throw ContentParseException(
            'unknown station behavior type: ${json['type']}');
    }
  }
}

/// Hands out an item (ingredient crates, drink machines) or a clean plate
/// (`item: "plate"`) when the player's hands are empty.
class DispenserBehavior extends StationBehavior {
  const DispenserBehavior({required this.item});

  /// Item id, or the special id `plate` for plate stacks / dish racks.
  final String item;
}

/// Hold-to-transform station (cutting board, sink). After [holdSeconds] of
/// held interaction the input listed in [produces] becomes the output.
/// Special ids: `plate_dirty` (a dirty plate) as input, `plate` (clean plate)
/// as output.
class ProcessorBehavior extends StationBehavior {
  const ProcessorBehavior({
    this.accepts = const [],
    required this.holdSeconds,
    this.effect,
    this.produces = const {},
    this.doneSfx,
    this.doneMessage,
  });

  /// Item ids allowed onto the station; empty accepts anything.
  final List<String> accepts;
  final double holdSeconds;

  /// Looping world effect shown while processing (e.g. `knife_cutting`).
  final String? effect;
  final Map<String, String> produces;

  /// SFX file (under assets/audio/) played when processing completes.
  final String? doneSfx;

  /// Toast shown when processing completes (e.g. washing a plate).
  final String? doneMessage;
}

/// Timed cooking station (stove). Per-item cook stages live on the item def;
/// any item with cook stages is accepted.
class CookerBehavior extends StationBehavior {
  const CookerBehavior();
}

/// Holds items for pickup/placement/combining (counter, plating counter,
/// sauce tray).
class StorageBehavior extends StationBehavior {
  const StorageBehavior({this.accepts = const [], this.capacity = 1});

  final List<String> accepts;
  final int capacity;
}

/// Serve finished plates here (serving window, serving cloche).
class ServingBehavior extends StationBehavior {
  const ServingBehavior();
}

/// Destroys held ingredients / scrapes plates clean.
class TrashBehavior extends StationBehavior {
  const TrashBehavior();
}

/// A counter belt that moves a held item into the next free work surface.
class ConveyorBehavior extends StationBehavior {
  const ConveyorBehavior({required this.dir, required this.speed});

  /// Cardinal direction: `N`, `E`, `S` or `W`.
  final String dir;
  int get dx => dir == 'E'
      ? 1
      : dir == 'W'
          ? -1
          : 0;
  int get dy => dir == 'S'
      ? 1
      : dir == 'N'
          ? -1
          : 0;

  /// Pixels per second.
  final double speed;
}

/// Malformed content JSON.
class ContentParseException implements Exception {
  ContentParseException(this.message);
  final String message;

  @override
  String toString() => 'ContentParseException: $message';
}

/// One logical grid tile kind, e.g. `cutting_board`.
class TileDef {
  const TileDef({
    required this.id,
    required this.sprite,
    required this.walkable,
    this.flammable = false,
    this.canHoldItem = false,
    this.fallbackColorArgb,
    this.animation,
    this.stationBehavior,
  });

  final String id;

  /// Sprite name inside a tile sheet (see content_index.json).
  final String sprite;
  final bool walkable;
  final bool flammable;
  final bool canHoldItem;

  /// Renderer fallback color (0xAARRGGBB) when the sprite is missing.
  final int? fallbackColorArgb;
  final TileAnimation? animation;
  final StationBehavior? stationBehavior;

  /// True when this tile's station needs a live Station instance for
  /// interaction state, including food in transit on belts.
  bool get needsStation => stationBehavior != null;

  factory TileDef.fromJson(Map<String, dynamic> json) {
    final station = json['station'];
    final animation = json['animation'];
    return TileDef(
      id: json['id'] as String? ??
          (throw ContentParseException('tile missing id')),
      sprite: json['sprite'] as String? ??
          (throw ContentParseException('tile ${json['id']} missing sprite')),
      walkable: json['walkable'] as bool? ??
          (throw ContentParseException('tile ${json['id']} missing walkable')),
      flammable: json['flammable'] as bool? ?? false,
      canHoldItem: json['canHoldItem'] as bool? ?? false,
      fallbackColorArgb: _parseColor(json['fallbackColor']),
      animation: animation is Map
          ? TileAnimation.fromJson(animation.cast<String, dynamic>())
          : null,
      stationBehavior: station is Map
          ? StationBehavior.fromJson(station.cast<String, dynamic>())
          : null,
    );
  }

  static int? _parseColor(Object? value) {
    if (value is! String) return null;
    var hex = value.trim();
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.length == 6) hex = 'FF$hex';
    return int.tryParse(hex, radix: 16);
  }
}
