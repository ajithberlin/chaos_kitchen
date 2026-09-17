/// Item definitions loaded from `assets/content/items/items.json`.
///
/// Pure Dart (no Flutter imports).
library;

import 'tile_def.dart' show ContentParseException;

/// One timed cooking stage for an item on a cooker station (e.g. a patty on a
/// stove): when the station's cook clock reaches [at] seconds the item
/// becomes [becomes].
class CookStage {
  const CookStage({
    required this.at,
    required this.becomes,
    this.warn = false,
    this.sfx,
    this.message,
  });

  /// Seconds of cooking at which this stage applies.
  final double at;

  /// Item id the cooked item turns into.
  final String becomes;

  /// True for the "take it off NOW" window (renders the progress ring red-ish).
  final bool warn;

  /// SFX file (under assets/audio/) played when this stage transitions.
  final String? sfx;

  /// Toast shown when this stage transitions (e.g. `Burnt!`).
  final String? message;

  factory CookStage.fromJson(Map<String, dynamic> json) => CookStage(
        at: (json['at'] as num?)?.toDouble() ??
            (throw ContentParseException('cook stage missing at')),
        becomes: json['becomes'] as String? ??
            (throw ContentParseException('cook stage missing becomes')),
        warn: json['warn'] as bool? ?? false,
        sfx: json['sfx'] as String?,
        message: json['message'] as String?,
      );
}

/// One carryable ingredient / dish, e.g. `tomato_raw`.
class ItemDef {
  const ItemDef({
    required this.id,
    required this.sprite,
    this.platable = false,
    this.cookStages = const [],
  });

  final String id;

  /// Sprite name inside an item sheet (see content_index.json).
  final String sprite;

  /// True when the item may be placed onto a plate.
  final bool platable;

  /// Cook stages on a cooker station, ordered by [CookStage.at]. Empty means
  /// the item can never be cooked (and is rejected by cookers).
  final List<CookStage> cookStages;

  factory ItemDef.fromJson(Map<String, dynamic> json) {
    final cook = json['cook'];
    final stages = <CookStage>[];
    if (cook is Map) {
      final rawStages = cook['stages'];
      if (rawStages is List) {
        for (final s in rawStages) {
          if (s is Map) stages.add(CookStage.fromJson(s.cast<String, dynamic>()));
        }
      }
    }
    return ItemDef(
      id: json['id'] as String? ??
          (throw ContentParseException('item missing id')),
      sprite: json['sprite'] as String? ??
          (throw ContentParseException('item ${json['id']} missing sprite')),
      platable: json['platable'] as bool? ?? false,
      cookStages: List<CookStage>.unmodifiable(stages),
    );
  }
}
