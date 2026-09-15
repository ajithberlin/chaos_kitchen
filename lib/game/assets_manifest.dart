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
/// JSON contract (e.g. chef1.json):
///   {"cell":[48,48],
///    "rows":["idle_down","idle_left","idle_right","idle_up",
///            "walk_down","walk_left","walk_right","walk_up"],
///    "frames_per_row":4}
class CharacterSheet {
  CharacterSheet({required this.image, required this.animations});

  final Image? image;
  final Map<String, SpriteAnimation> animations;
}

/// Central, fault-tolerant loader for every art asset in the game.
class AssetManifest {
  AssetManifest({
    required this.tiles,
    required this.items,
    required this.icons,
    required this.characters,
  });

  final IndexedSpriteSheet tiles;
  final IndexedSpriteSheet items;
  final IndexedSpriteSheet icons;

  /// Character id -> sheet, e.g. 'chef1', 'cat', or 'raccoon'.
  final Map<String, CharacterSheet> characters;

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
    'idle_right',
    'idle_up',
    'walk_down',
    'walk_left',
    'walk_right',
    'walk_up',
  ];
  static const int characterCell = 48;
  static const int characterFramesPerRow = 4;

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

  static Future<AssetManifest> load() async {
    final tiles = await _loadSheet(
      imagePath: 'tiles/kitchen_tiles.png',
      jsonPath: 'assets/images/tiles/kitchen_tiles.json',
      fallbackOrder: tileOrder,
      fallbackCell: 32,
    );
    final items = await _loadSheet(
      imagePath: 'items/items.png',
      jsonPath: 'assets/images/items/items.json',
      fallbackOrder: itemOrder,
      fallbackCell: 32,
    );
    final icons = await _loadSheet(
      imagePath: 'ui/icons.png',
      jsonPath: 'assets/images/ui/icons.json',
      fallbackOrder: iconOrder,
      fallbackCell: 32,
    );
    final chef1 = await _loadCharacter(
      'characters/chef1.png',
      'assets/images/characters/chef1.json',
    );
    final chef2 = await _loadCharacter(
      'characters/chef2.png',
      'assets/images/characters/chef2.json',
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
    return AssetManifest(
      tiles: tiles,
      items: items,
      icons: icons,
      characters: {
        'chef1': chef1,
        'chef2': chef2,
        'cat': cat,
        'dog': dog,
        'raccoon': raccoon,
        'chicken': chicken,
      },
    );
  }
}
