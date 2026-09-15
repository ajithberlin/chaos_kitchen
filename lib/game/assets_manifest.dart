import 'dart:convert';
import 'dart:ui' show Image;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/services.dart' show rootBundle;

/// A sprite sheet whose cells are addressable by logical name.
///
/// JSON contract (e.g. kitchen_tiles.json):
///   {"tile_size":32, "tiles":{"floor_a":[col,row], ...}}
///
/// If the JSON sidecar is missing or malformed, we fall back to a hardcoded
/// declaration order: the i-th name maps to cell (i % columns, i ~/ columns).
class IndexedSpriteSheet {
  IndexedSpriteSheet({
    required this.image,
    required this.cellSize,
    required this.rects,
  });

  final Image? image; // null -> callers draw colored-rect fallbacks
  final int cellSize;
  final Map<String, Vector2> rects; // name -> srcPosition (pixels)

  bool has(String name) => rects.containsKey(name);

  /// Sprite for [name]; falls back to the first known cell, then to a 1x1
  /// corner cell so that rendering never throws.
  Sprite sprite(String name) {
    final img = image;
    final src =
        rects[name] ?? (rects.isNotEmpty ? rects.values.first : Vector2.zero());
    if (img == null) {
      // A Sprite needs an Image; callers must null-check [image] first.
      throw StateError('IndexedSpriteSheet.sprite() called without an image');
    }
    return Sprite(img,
        srcPosition: src, srcSize: Vector2.all(cellSize.toDouble()));
  }
}

/// Animations for one kitchen character sheet.
///
/// JSON contract (e.g. cat.json):
///   {"cell":[48,48],
///    "rows":["idle_down","idle_left","idle_up",
///            "walk_down","walk_left","walk_up"],
///    "frames_per_row":4}
class CharacterSheet {
  CharacterSheet({required this.image, required this.animations});

  final Image? image;
  final Map<String, SpriteAnimation> animations;
}

/// One shared world-space effect strip, independent from a character sheet.
class EffectSheet {
  EffectSheet({required this.image, required this.animation});

  final Image? image;
  final SpriteAnimation? animation;
}

/// Central, fault-tolerant loader for every art asset in the game.
class AssetManifest {
  AssetManifest({
    required this.tiles,
    required this.cafeTiles,
    required this.items,
    required this.cafeItems,
    required this.icons,
    required this.characters,
    required this.effects,
  });

  final IndexedSpriteSheet tiles;
  final IndexedSpriteSheet cafeTiles;
  final IndexedSpriteSheet items;
  final IndexedSpriteSheet cafeItems;
  final IndexedSpriteSheet icons;

  /// Character id -> animal sheet, e.g. 'cat', 'dog', or 'raccoon'.
  final Map<String, CharacterSheet> characters;

  /// Shared effect id -> standalone animation strip.
  final Map<String, EffectSheet> effects;

  IndexedSpriteSheet tilesFor(String theme) =>
      theme == 'cafe' ? cafeTiles : tiles;

  IndexedSpriteSheet itemsForSprite(String spriteName) =>
      spriteName.startsWith('drink_') ? cafeItems : items;

  // ---- Hardcoded fallback orders (match the asset contract) ----
  static const List<String> tileOrder = [
    'floor_a',
    'floor_b',
    'wall',
    'counter',
    'cutting_board',
    'stove',
    'sink',
    'crate_tomato',
    'crate_patty',
    'crate_bun',
    'plate_stack',
    'serving_window',
    'trash_bin',
    'fire',
    'dish_rack',
    'dish_crate_ramen',
    'dish_crate_sushi',
    'dish_crate_pizza',
    'plating_counter',
    'serving_cloche',
    'sauce_tray',
  ];
  static const List<String> cafeTileOrder = [
    'coffee_machine',
    'counter',
    'crate_bun',
    'crate_patty',
    'crate_tomato',
    'cup_stack',
    'cutting_board',
    'dish_crate_pizza',
    'dish_crate_ramen',
    'dish_crate_sushi',
    'dish_rack',
    'drink_crate_coffee',
    'drink_crate_latte',
    'drink_crate_matcha',
    'drink_crate_milkshake',
    'fire',
    'floor_a',
    'floor_b',
    'latte_station',
    'matcha_station',
    'milkshake_blender',
    'menu_board',
    'pastry_case',
    'plate_stack',
    'plating_counter',
    'sauce_tray',
    'serving_cloche',
    'serving_window',
    'sink',
    'stove',
    'trash_bin',
    'wall',
    'register',
    'shelf',
    'table',
    'chair',
    'booth',
    'plant',
    'pendant_lamp',
    'fridge',
    'oven',
    'ice_bin',
    'staff_door',
    'cafe_door',
    'window',
    'coffee_bags',
    'grinder',
    'milk_steamer',
    'syrup_bottles',
    'mugs_cups',
    'display_case',
    'food_croissant',
    'food_muffin',
    'food_cookie',
    'food_brownie',
    'food_cheesecake',
    'food_donut',
    'food_sandwich',
    'drink_coffee',
    'drink_latte',
    'drink_iced_coffee',
    'drink_matcha_latte',
    'drink_frappe',
    'drink_hot_chocolate',
  ];
  static const List<String> itemOrder = [
    'tomato_raw',
    'tomato_chopped',
    'patty_raw',
    'patty_cooked',
    'patty_burnt',
    'bun',
    'plate_empty',
    'plate_burger',
    'plate_salad',
    'plate_full',
    'plate_dirty',
    'key_icon',
    'dish_ramen',
    'dish_sushi',
    'dish_pizza',
    'dish_curry',
    'dish_bento',
    'dish_dumplings',
  ];
  static const List<String> cafeItemOrder = [
    'drink_coffee',
    'drink_latte',
    'drink_milkshake',
    'drink_matcha_latte',
  ];
  static const List<String> iconOrder = [
    'coin',
    'star',
    'timer',
    'flame',
    'heart',
  ];
  static const List<String> characterRows = [
    'idle_down',
    'idle_left',
    'idle_up',
    'walk_down',
    'walk_left',
    'walk_up',
  ];
  static const int characterCell = 48;
  static const int characterFramesPerRow = 4;
  static const int effectCell = 48;
  static const int effectFramesPerRow = 4;

  static Future<Image?> _tryLoadImage(String path) async {
    try {
      return await Flame.images.load(path);
    } catch (_) {
      return null; // renderer falls back to flat colors
    }
  }

  static Future<Map<String, dynamic>?> _tryLoadJson(String path) async {
    try {
      final raw = await rootBundle.loadString(path);
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<IndexedSpriteSheet> _loadSheet({
    required String imagePath,
    required String jsonPath,
    required List<String> fallbackOrder,
    required int fallbackCell,
  }) async {
    final image = await _tryLoadImage(imagePath);
    final json = await _tryLoadJson(jsonPath);

    int cell = fallbackCell;
    final rects = <String, Vector2>{};
    final tiles = json?['tiles'];
    if (json != null && json['tile_size'] is int) {
      cell = json['tile_size'] as int;
    }
    if (tiles is Map) {
      tiles.forEach((key, value) {
        if (value is List && value.length >= 2) {
          final col = (value[0] as num).toInt();
          final row = (value[1] as num).toInt();
          rects[key.toString()] =
              Vector2((col * cell).toDouble(), (row * cell).toDouble());
        }
      });
    }
    if (rects.isEmpty) {
      // Fallback: declaration order laid out left-to-right, top-to-bottom.
      final width =
          image?.width.toInt() ?? (fallbackCell * fallbackOrder.length);
      final columns = width ~/ cell > 0 ? width ~/ cell : 1;
      for (var i = 0; i < fallbackOrder.length; i++) {
        rects[fallbackOrder[i]] = Vector2(
          ((i % columns) * cell).toDouble(),
          ((i ~/ columns) * cell).toDouble(),
        );
      }
    }
    return IndexedSpriteSheet(image: image, cellSize: cell, rects: rects);
  }

  static Future<CharacterSheet> _loadCharacter(
      String imagePath, String jsonPath) async {
    final image = await _tryLoadImage(imagePath);
    final json = await _tryLoadJson(jsonPath);

    var cell = characterCell;
    var rows = characterRows;
    var frames = characterFramesPerRow;
    if (json != null) {
      final cellArr = json['cell'];
      if (cellArr is List && cellArr.isNotEmpty) {
        cell = (cellArr[0] as num).toInt();
      }
      final rowArr = json['rows'];
      if (rowArr is List && rowArr.isNotEmpty) {
        rows = rowArr.map((e) => e.toString()).toList();
      }
      final f = json['frames_per_row'];
      if (f is int && f > 0) frames = f;
    }

    final animations = <String, SpriteAnimation>{};
    if (image != null) {
      for (var r = 0; r < rows.length; r++) {
        final name = rows[r];
        final isIdle = name.startsWith('idle');
        animations[name] = SpriteAnimation.fromFrameData(
          image,
          SpriteAnimationData.sequenced(
            amount: frames,
            stepTime: isIdle ? 0.28 : 0.12,
            textureSize: Vector2.all(cell.toDouble()),
            texturePosition: Vector2(0, (r * cell).toDouble()),
          ),
        );
      }
    }
    return CharacterSheet(image: image, animations: animations);
  }

  static Future<EffectSheet> _loadEffect(
      String imagePath, String jsonPath, String fallbackName) async {
    final image = await _tryLoadImage(imagePath);
    final json = await _tryLoadJson(jsonPath);

    var cell = effectCell;
    var name = fallbackName;
    var frames = effectFramesPerRow;
    if (json != null) {
      final cellArr = json['cell'];
      if (cellArr is List && cellArr.isNotEmpty) {
        cell = (cellArr[0] as num).toInt();
      }
      final rowArr = json['rows'];
      if (rowArr is List && rowArr.isNotEmpty) {
        name = rowArr.first.toString();
      }
      final f = json['frames_per_row'];
      if (f is int && f > 0) frames = f;
    }

    final animation = image == null
        ? null
        : SpriteAnimation.fromFrameData(
            image,
            SpriteAnimationData.sequenced(
              amount: frames,
              stepTime: name == 'sprint_wind' ? 0.08 : 0.12,
              textureSize: Vector2.all(cell.toDouble()),
            ),
          );
    return EffectSheet(image: image, animation: animation);
  }

  static Future<AssetManifest> load() async {
    final tiles = await _loadSheet(
      imagePath: 'tiles/kitchen_dishes_tiles.png',
      jsonPath: 'assets/images/tiles/kitchen_dishes_tiles.json',
      fallbackOrder: tileOrder,
      fallbackCell: 32,
    );
    final items = await _loadSheet(
      imagePath: 'items/dishes_items.png',
      jsonPath: 'assets/images/items/dishes_items.json',
      fallbackOrder: itemOrder,
      fallbackCell: 32,
    );
    final cafeItems = await _loadSheet(
      imagePath: 'items/cafe_drinks.png',
      jsonPath: 'assets/images/items/cafe_drinks.json',
      fallbackOrder: cafeItemOrder,
      fallbackCell: 32,
    );
    final cafeTiles = await _loadSheet(
      imagePath: 'tiles/cafe_dishes_tiles.png',
      jsonPath: 'assets/images/tiles/cafe_dishes_tiles.json',
      fallbackOrder: cafeTileOrder,
      fallbackCell: 32,
    );
    final icons = await _loadSheet(
      imagePath: 'ui/icons.png',
      jsonPath: 'assets/images/ui/icons.json',
      fallbackOrder: iconOrder,
      fallbackCell: 32,
    );
    final cat = await _loadCharacter(
      'characters/cat.png',
      'assets/images/characters/cat.json',
    );
    final dog = await _loadCharacter(
      'characters/dog.png',
      'assets/images/characters/dog.json',
    );
    final raccoon = await _loadCharacter(
      'characters/raccoon.png',
      'assets/images/characters/raccoon.json',
    );
    final chicken = await _loadCharacter(
      'characters/chicken.png',
      'assets/images/characters/chicken.json',
    );
    final knifeCutting = await _loadEffect(
      'effects/knife_cutting.png',
      'assets/images/effects/knife_cutting.json',
      'knife_cutting',
    );
    final washBubbles = await _loadEffect(
      'effects/wash_bubbles.png',
      'assets/images/effects/wash_bubbles.json',
      'wash_bubbles',
    );
    final sprintWind = await _loadEffect(
      'effects/sprint_wind.png',
      'assets/images/effects/sprint_wind.json',
      'sprint_wind',
    );
    final sprintDirt = await _loadEffect(
      'effects/dirt_sprint.png',
      'assets/images/effects/dirt_sprint.json',
      'dirt_sprint',
    );
    return AssetManifest(
      tiles: tiles,
      cafeTiles: cafeTiles,
      items: items,
      cafeItems: cafeItems,
      icons: icons,
      characters: {
        'cat': cat,
        'dog': dog,
        'raccoon': raccoon,
        'chicken': chicken,
      },
      effects: {
        'knife_cutting': knifeCutting,
        'wash_bubbles': washBubbles,
        'sprint_wind': sprintWind,
        'dirt_sprint': sprintDirt,
      },
    );
  }
}
