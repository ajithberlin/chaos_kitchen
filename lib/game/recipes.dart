import 'components/item.dart';

/// A recipe is an unordered multiset of prepared ingredients on a plate.
class Recipe {
  const Recipe({
    required this.id,
    required this.label,
    required this.required,
    required this.baseScore,
    required this.timeLimit,
    required this.weight,
  });

  final String id;
  final String label;

  /// Required ingredients (order-insensitive match, GDD 4.3/4.5).
  final List<ItemKind> required;
  final int baseScore;

  /// Seconds before the order times out.
  final double timeLimit;

  /// Weight for the weighted-random order generator.
  final int weight;

  /// Sprite names used by the HUD order cards.
  List<String> get iconNames => required.map(itemSpriteName).toList();
}

/// Sprite name for a raw ingredient kind.
String itemSpriteName(ItemKind kind) {
  switch (kind) {
    case ItemKind.tomatoRaw:
      return 'tomato_raw';
    case ItemKind.tomatoChopped:
      return 'tomato_chopped';
    case ItemKind.pattyRaw:
      return 'patty_raw';
    case ItemKind.pattyCooked:
      return 'patty_cooked';
    case ItemKind.pattyBurnt:
      return 'patty_burnt';
    case ItemKind.bun:
      return 'bun';
    case ItemKind.ramen:
      return 'dish_ramen';
    case ItemKind.sushi:
      return 'dish_sushi';
    case ItemKind.pizza:
      return 'dish_pizza';
  }
}

/// True if the ingredient is allowed to go onto a plate.
bool isPlatable(ItemKind kind) {
  return kind == ItemKind.tomatoChopped ||
      kind == ItemKind.pattyCooked ||
      kind == ItemKind.bun ||
      kind == ItemKind.ramen ||
      kind == ItemKind.sushi ||
      kind == ItemKind.pizza;
}

/// Recipe book (GDD 4.3).
class Recipes {
  static const salad = Recipe(
    id: 'salad',
    label: 'Salad',
    required: [ItemKind.tomatoChopped],
    baseScore: 40,
    timeLimit: 45,
    weight: 3,
  );

  static const burger = Recipe(
    id: 'burger',
    label: 'Burger',
    required: [ItemKind.pattyCooked, ItemKind.bun],
    baseScore: 70,
    timeLimit: 60,
    weight: 2,
  );

  static const deluxe = Recipe(
    id: 'deluxe',
    label: 'Deluxe',
    required: [ItemKind.tomatoChopped, ItemKind.pattyCooked, ItemKind.bun],
    baseScore: 110,
    timeLimit: 75,
    weight: 1,
  );

  static const ramen = Recipe(
    id: 'ramen',
    label: 'Ramen',
    required: [ItemKind.ramen],
    baseScore: 65,
    timeLimit: 55,
    weight: 3,
  );

  static const sushi = Recipe(
    id: 'sushi',
    label: 'Sushi',
    required: [ItemKind.sushi],
    baseScore: 75,
    timeLimit: 55,
    weight: 2,
  );

  static const pizza = Recipe(
    id: 'pizza',
    label: 'Pizza',
    required: [ItemKind.pizza],
    baseScore: 85,
    timeLimit: 55,
    weight: 1,
  );

  static const all = [salad, burger, deluxe, ramen, sushi, pizza];

  static Recipe byId(String id) => all.firstWhere((r) => r.id == id);
}

/// Exact multiset equality between plate contents and a recipe.
bool multisetEquals(List<ItemKind> a, List<ItemKind> b) {
  if (a.length != b.length) return false;
  final counts = <ItemKind, int>{};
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
bool isSubsetOfRecipe(List<ItemKind> plate, List<ItemKind> recipe) {
  final counts = <ItemKind, int>{};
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
