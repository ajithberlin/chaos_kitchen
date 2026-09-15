/// Ingredient kinds tracked by the game logic.
enum ItemKind {
  tomatoRaw,
  tomatoChopped,
  pattyRaw,
  pattyCooked,
  pattyBurnt,
  bun,
  ramen,
  sushi,
  pizza,
}

/// A carried / placed thing. Either a raw ingredient ([kind] != null) or a
/// plate ([isPlate] == true) that accumulates ingredients.
class Item {
  Item.ingredient(this.kind)
      : isPlate = false,
        dirty = false;

  Item.plate()
      : kind = null,
        isPlate = true,
        dirty = false;

  final ItemKind? kind;
  final bool isPlate;

  /// Plates returned from the serving window are dirty until washed.
  bool dirty;

  /// Ingredients on the plate (only meaningful when [isPlate]).
  final List<ItemKind> plateContents = <ItemKind>[];

  bool get isEmptyPlate => isPlate && plateContents.isEmpty;

  Item clone() {
    final c = isPlate ? Item.plate() : Item.ingredient(kind!);
    c.dirty = dirty;
    c.plateContents.addAll(plateContents);
    return c;
  }

  /// Sprite name in items.png for rendering / HUD.
  String get spriteName {
    if (!isPlate) {
      switch (kind!) {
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
    if (dirty) return 'plate_dirty';
    if (plateContents.isEmpty) return 'plate_empty';
    if (plateContents.length >= 3) return 'plate_full';
    if (plateContents.length == 1 &&
        plateContents.first == ItemKind.tomatoChopped) {
      return 'plate_salad';
    }
    if (plateContents.length == 1) {
      switch (plateContents.first) {
        case ItemKind.ramen:
          return 'dish_ramen';
        case ItemKind.sushi:
          return 'dish_sushi';
        case ItemKind.pizza:
          return 'dish_pizza';
        default:
          break;
      }
    }
    return 'plate_burger';
  }
}
