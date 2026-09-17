import 'package:flutter/foundation.dart' show debugPrint;

import '../registry/content_database.dart';
import '../registry/recipe_def.dart';

/// A carried / placed thing. Either an ingredient ([itemId] != null, an id
/// from the item registry) or a plate ([isPlate] == true) that accumulates
/// ingredient ids.
class Item {
  Item.ingredient(this.itemId)
      : isPlate = false,
        dirty = false;

  Item.plate({this.plateId})
      : itemId = null,
        isPlate = true,
        dirty = false;

  int? plateId;

  final String? itemId;
  final bool isPlate;

  /// Plates returned from the serving window are dirty until washed.
  bool dirty;

  /// Ingredients on the plate (only meaningful when [isPlate]).
  final List<String> plateContents = <String>[];

  static const String _platePrefix = 'plate:';

  /// Wire id for network snapshots (protocol ck2): the item id for
  /// ingredients; for plates a `plate_empty` / `plate_dirty` /
  /// `plate:<itemId>,<itemId>` encoding whose contents are item ids.
  String get netId {
    if (!isPlate) return itemId!;
    final body = _plateNetId;
    return plateId == null ? body : 'tracked:$plateId:$body';
  }

  String get _plateNetId {
    if (dirty) return 'plate_dirty';
    if (plateContents.isEmpty) return 'plate_empty';
    return '$_platePrefix${plateContents.join(',')}';
  }

  /// Rebuilds an item from its [netId], used to render items that arrive over
  /// the network (clients never own item logic, only its appearance).
  factory Item.fromNetId(String id) {
    if (id.startsWith('tracked:')) {
      final split = id.indexOf(':', 8);
      final item = Item.fromNetId(id.substring(split + 1));
      item.plateId = int.parse(id.substring(8, split));
      return item;
    }
    if (id == 'plate_empty') return Item.plate();
    if (id == 'plate_dirty') return Item.plate()..dirty = true;
    if (id.startsWith(_platePrefix)) {
      final plate = Item.plate();
      plate.plateContents.addAll(id
          .substring(_platePrefix.length)
          .split(',')
          .where((e) => e.isNotEmpty));
      return plate;
    }
    final db = ContentDatabase.instance;
    if (db != null && !db.items.contains(id)) {
      // Data-driven content makes unknown ids a real possibility; never
      // silently pretend it is an empty plate without saying so.
      debugPrint('Item.fromNetId: unknown item id "$id"; using empty plate');
      return Item.plate();
    }
    return Item.ingredient(id);
  }

  bool get isEmptyPlate => isPlate && plateContents.isEmpty;

  Item clone() {
    final c = isPlate ? Item.plate(plateId: plateId) : Item.ingredient(itemId!);
    c.dirty = dirty;
    c.plateContents.addAll(plateContents);
    return c;
  }

  /// Sprite name for rendering / HUD.
  String get spriteName {
    final db = ContentDatabase.instance;
    if (!isPlate) {
      final id = itemId!;
      return db?.items.maybe(id)?.sprite ?? id;
    }
    if (dirty) return 'plate_dirty';
    if (plateContents.isEmpty) return 'plate_empty';

    final recipes = db?.recipes.all ?? const <Recipe>[];
    // Exact recipe match wins (deluxe -> plate_full, burger -> plate_burger).
    for (final r in recipes) {
      if (multisetEquals(plateContents, r.required)) return r.plateSprite;
    }
    if (plateContents.length == 1) {
      final only = plateContents.first;
      // A recipe that is exactly this item (salad, ramen, the drinks) ...
      for (final r in recipes) {
        if (r.required.length == 1 && r.required.first == only) {
          return r.plateSprite;
        }
      }
      // ... otherwise the first recipe containing it (bun/patty -> burger).
      for (final r in recipes) {
        if (r.required.contains(only)) return r.plateSprite;
      }
      return db?.items.maybe(only)?.sprite ?? only;
    }
    return plateContents.length >= 3 ? 'plate_full' : 'plate_burger';
  }
}
