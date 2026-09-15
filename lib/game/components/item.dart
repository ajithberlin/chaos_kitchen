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
  coffee,
  latte,
  milkshake,
  matchaLatte,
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

  /// Rebuilds an item from its [spriteName], used to render items that arrive
  /// over the network (clients never own item logic, only its appearance).
  factory Item.fromSpriteName(String name) {
    switch (name) {
      case 'plate_empty':
        return Item.plate();
      case 'plate_dirty':
        return Item.plate()..dirty = true;
      case 'plate_salad':
        return Item.plate()..plateContents.add(ItemKind.tomatoChopped);
      case 'plate_burger':
        return Item.plate()
          ..plateContents.addAll([ItemKind.bun, ItemKind.pattyCooked]);
      case 'plate_full':
        return Item.plate()
          ..plateContents.addAll(
              [ItemKind.bun, ItemKind.pattyCooked, ItemKind.tomatoChopped]);
      case 'tomato_raw':
        return Item.ingredient(ItemKind.tomatoRaw);
      case 'tomato_chopped':
        return Item.ingredient(ItemKind.tomatoChopped);
      case 'patty_raw':
        return Item.ingredient(ItemKind.pattyRaw);
      case 'patty_cooked':
        return Item.ingredient(ItemKind.pattyCooked);
      case 'patty_burnt':
        return Item.ingredient(ItemKind.pattyBurnt);
      case 'bun':
        return Item.ingredient(ItemKind.bun);
      case 'dish_ramen':
        return Item.ingredient(ItemKind.ramen);
      case 'dish_sushi':
        return Item.ingredient(ItemKind.sushi);
      case 'dish_pizza':
        return Item.ingredient(ItemKind.pizza);
      case 'drink_coffee':
        return Item.ingredient(ItemKind.coffee);
      case 'drink_latte':
        return Item.ingredient(ItemKind.latte);
      case 'drink_milkshake':
        return Item.ingredient(ItemKind.milkshake);
      case 'drink_matcha_latte':
        return Item.ingredient(ItemKind.matchaLatte);
      default:
        return Item.plate();
    }
  }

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
        case ItemKind.coffee:
          return 'drink_coffee';
        case ItemKind.latte:
          return 'drink_latte';
        case ItemKind.milkshake:
          return 'drink_milkshake';
        case ItemKind.matchaLatte:
          return 'drink_matcha_latte';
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
        case ItemKind.coffee:
          return 'drink_coffee';
        case ItemKind.latte:
          return 'drink_latte';
        case ItemKind.milkshake:
          return 'drink_milkshake';
        case ItemKind.matchaLatte:
          return 'drink_matcha_latte';
        default:
          break;
      }
    }
    return 'plate_burger';
  }
}
