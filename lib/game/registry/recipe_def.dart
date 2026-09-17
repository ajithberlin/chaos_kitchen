/// Recipe definitions loaded from `assets/content/recipes/recipes.json`.
///
/// Pure Dart (no Flutter imports).
library;

import 'item_def.dart';
import 'tile_def.dart' show ContentParseException;

/// A recipe is an unordered multiset of prepared ingredients on a plate.
class Recipe {
  const Recipe({
    required this.id,
    required this.label,
    required this.required,
    required this.baseScore,
    required this.timeLimit,
    required this.weight,
    required this.plateSprite,
  });

  final String id;
  final String label;

  /// Required ingredient item ids (order-insensitive match, GDD 4.3/4.5).
  final List<String> required;
  final int baseScore;

  /// Seconds before the order times out.
  final double timeLimit;

  /// Weight for the weighted-random order generator.
  final int weight;

  /// Sprite for the finished served dish on a plate.
  final String plateSprite;

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
        id: json['id'] as String? ??
            (throw ContentParseException('recipe missing id')),
        label: json['label'] as String? ?? json['id'] as String? ?? '?',
        required: ((json['requires'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(growable: false),
        baseScore: (json['baseScore'] as num?)?.toInt() ?? 0,
        timeLimit: (json['timeLimit'] as num?)?.toDouble() ?? 45,
        weight: (json['weight'] as num?)?.toInt() ?? 1,
        plateSprite: json['plateSprite'] as String? ?? 'plate_full',
      );

  /// Sprite names used by the HUD order cards.
  List<String> iconNames(Map<String, ItemDef> itemsById) => required
      .map((id) => itemsById[id]?.sprite ?? id)
      .toList(growable: false);

  /// Sprite name for the finished served dish.
  String get dishSpriteName => plateSprite;
}

/// Exact multiset equality between plate contents and a recipe.
bool multisetEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  final counts = <String, int>{};
  for (final k in a) {
    counts[k] = (counts[k] ?? 0) + 1;
  }
  for (final k in b) {
    final c = counts[k] ?? 0;
    if (c == 0) return false;
    counts[k] = c - 1;
  }
  return true;
}

/// True if every plate item belongs to the recipe (strict subset allowed).
bool isSubsetOfRecipe(List<String> plate, List<String> recipe) {
  final counts = <String, int>{};
  for (final k in recipe) {
    counts[k] = (counts[k] ?? 0) + 1;
  }
  for (final k in plate) {
    final c = counts[k] ?? 0;
    if (c == 0) return false;
    counts[k] = c - 1;
  }
  return true;
}
