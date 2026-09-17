import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../level/level_def.dart';
import '../systems/match_balance.dart';
import 'content_validator.dart';
import 'item_def.dart';
import 'recipe_def.dart';
import 'tile_def.dart';

/// Reads a content file by its asset path (e.g. `assets/content/...`).
/// Returns null when the file does not exist. Injected so the database stays
/// usable from Flutter (rootBundle), tests and pure-Dart CLI tools alike.
typedef ContentReader = Future<String?> Function(String path);

/// A content reference could not be resolved or content failed validation.
class ContentException implements Exception {
  ContentException(this.message, [this.errors = const []]);

  final String message;

  /// All cross-reference problems found (empty for single lookup failures).
  final List<String> errors;

  @override
  String toString() => errors.isEmpty
      ? 'ContentException: $message'
      : 'ContentException: $message\n  ${errors.join('\n  ')}';
}

/// Base class for the four id-keyed content registries.
class ContentRegistry<T> {
  ContentRegistry(String kind, Iterable<T> entries, String Function(T) idOf)
      : _kind = kind,
        _byId = {for (final e in entries) idOf(e): e} {
    final seen = <String>{};
    for (final e in entries) {
      if (!seen.add(idOf(e))) {
        throw ContentException('duplicate $kind id: ${idOf(e)}');
      }
    }
  }

  final String _kind;
  final Map<String, T> _byId;

  List<T> get all => List<T>.unmodifiable(_byId.values);
  List<String> get ids => List<String>.unmodifiable(_byId.keys);
  Map<String, T> get asMap => Map<String, T>.unmodifiable(_byId);
  bool contains(String id) => _byId.containsKey(id);
  T? maybe(String id) => _byId[id];

  /// Lookup that fails loudly: unknown content ids are a content bug.
  T byId(String id) {
    final value = _byId[id];
    if (value == null) {
      throw ContentException(
          'unknown $_kind id: "$id" (known: ${_byId.keys.join(', ')})');
    }
    return value;
  }
}

class TileRegistry extends ContentRegistry<TileDef> {
  TileRegistry(Iterable<TileDef> entries) : super('tile', entries, (t) => t.id);
}

class ItemRegistry extends ContentRegistry<ItemDef> {
  ItemRegistry(Iterable<ItemDef> entries) : super('item', entries, (t) => t.id);
}

class RecipeRegistry extends ContentRegistry<Recipe> {
  RecipeRegistry(Iterable<Recipe> entries)
      : super('recipe', entries, (t) => t.id);
}

class LevelRegistry extends ContentRegistry<LevelDef> {
  LevelRegistry(Iterable<LevelDef> entries)
      : super('level', entries, (t) => t.id);
}

/// One sprite sheet listed in content_index.json.
class SheetRef {
  const SheetRef({
    required this.name,
    required this.role,
    this.theme,
    required this.image,
    required this.index,
  });

  final String name;

  /// `tiles`, `items` or `ui`.
  final String role;

  /// Tile sheets only: which level tileset (`kitchen` / `cafe`) they serve.
  final String? theme;
  final String image;
  final String index;

  factory SheetRef.fromJson(Map<String, dynamic> json) => SheetRef(
        name: json['name'] as String? ??
            (throw ContentException('sheet entry missing name')),
        role: json['role'] as String? ?? 'items',
        theme: json['theme'] as String?,
        image: json['image'] as String? ??
            (throw ContentException('sheet entry missing image')),
        index: json['index'] as String? ??
            (throw ContentException('sheet entry missing index')),
      );
}

/// One character sheet listed in content_index.json.
class CharacterRef {
  const CharacterRef(
      {required this.id, required this.image, required this.index});

  final String id;
  final String image;
  final String index;

  factory CharacterRef.fromJson(Map<String, dynamic> json) => CharacterRef(
        id: json['id'] as String? ??
            (throw ContentException('character entry missing id')),
        image: json['image'] as String? ?? '',
        index: json['index'] as String? ?? '',
      );
}

/// One looping world-effect strip listed in content_index.json.
class EffectRef {
  const EffectRef({required this.id, required this.image, required this.index});

  final String id;
  final String image;
  final String index;

  factory EffectRef.fromJson(Map<String, dynamic> json) => EffectRef(
        id: json['id'] as String? ??
            (throw ContentException('effect entry missing id')),
        image: json['image'] as String? ?? '',
        index: json['index'] as String? ?? '',
      );
}

/// Parsed `content_index.json`: the inventory of everything the game loads.
class ContentIndex {
  const ContentIndex({
    required this.version,
    required this.sheets,
    required this.characters,
    required this.effects,
    required this.tileFiles,
    required this.itemFiles,
    required this.recipeFiles,
    required this.levelFiles,
    this.balanceFiles = const [],
    this.campaignFile,
  });

  final int version;
  final List<SheetRef> sheets;
  final List<CharacterRef> characters;
  final List<EffectRef> effects;
  final List<String> tileFiles;
  final List<String> itemFiles;
  final List<String> recipeFiles;
  final List<String> levelFiles;
  final List<String> balanceFiles;
  final String? campaignFile;

  static const String path = 'assets/content/content_index.json';

  factory ContentIndex.fromJson(Map<String, dynamic> json) {
    List<String> stringList(String key) => ((json[key] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(growable: false);
    List<T> mapList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
      return ((json[key] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => fromJson(e.cast<String, dynamic>()))
          .toList(growable: false);
    }

    return ContentIndex(
      version: (json['version'] as num?)?.toInt() ?? 1,
      sheets: mapList('sheets', SheetRef.fromJson),
      characters: mapList('characters', CharacterRef.fromJson),
      effects: mapList('effects', EffectRef.fromJson),
      tileFiles: stringList('tileFiles'),
      itemFiles: stringList('itemFiles'),
      recipeFiles: stringList('recipeFiles'),
      levelFiles: stringList('levelFiles'),
      balanceFiles: stringList('balanceFiles'),
      campaignFile: json['campaignFile'] as String?,
    );
  }
}

/// All game content, loaded once at startup from `assets/content/`.
///
/// After a successful [loadFrom] the database is cross-validated; unknown ids
/// anywhere (level order pool, recipe ingredients, dispenser items, sprites)
/// throw a [ContentException] listing every problem at once.
class ContentDatabase {
  ContentDatabase._({
    required this.index,
    required this.tiles,
    required this.items,
    required this.recipes,
    required this.levels,
    required this.sheetSprites,
    required this.contentHash,
    required this.balance,
    required this.campaign,
  });

  final ContentIndex index;
  final MatchBalanceData balance;
  final Map<String, List<String>> campaign;
  final TileRegistry tiles;
  final ItemRegistry items;
  final RecipeRegistry recipes;
  final LevelRegistry levels;

  /// Sheet name -> sprite names found in its JSON sidecar.
  final Map<String, Set<String>> sheetSprites;

  /// First 8 hex chars of the SHA-1 over all content files. Sent in the
  /// network `start` message so host/client content mismatches fail loudly.
  final String contentHash;

  /// Every sprite name known across all sheets.
  Set<String> get allSprites =>
      sheetSprites.values.fold(<String>{}, (a, b) => a..addAll(b));

  /// The database loaded at startup. Null until [loadFrom] completes; the
  /// loading screen performs this before any gameplay screen can appear.
  static ContentDatabase? instance;

  /// Loads and validates the full content set via [readFile]. On success the
  /// result is also stored in [instance].
  static Future<ContentDatabase> loadFrom(ContentReader readFile) async {
    Future<String> required(String path) async {
      final text = await readFile(path);
      if (text == null) throw ContentException('missing content file: $path');
      return text;
    }

    final indexText = await required(ContentIndex.path);
    final index =
        ContentIndex.fromJson(_decodeMap(indexText, ContentIndex.path));

    final hashInput = StringBuffer(indexText);
    final tiles = <TileDef>[];
    final items = <ItemDef>[];
    final recipes = <Recipe>[];
    final levels = <LevelDef>[];

    for (final path in index.tileFiles) {
      final text = await required(path);
      hashInput.write(text);
      final raw = _decodeMap(text, path)['tiles'];
      if (raw is List) {
        for (final e in raw.whereType<Map>()) {
          tiles.add(TileDef.fromJson(e.cast<String, dynamic>()));
        }
      }
    }
    for (final path in index.itemFiles) {
      final text = await required(path);
      hashInput.write(text);
      final raw = _decodeMap(text, path)['items'];
      if (raw is List) {
        for (final e in raw.whereType<Map>()) {
          items.add(ItemDef.fromJson(e.cast<String, dynamic>()));
        }
      }
    }
    for (final path in index.recipeFiles) {
      final text = await required(path);
      hashInput.write(text);
      final raw = _decodeMap(text, path)['recipes'];
      if (raw is List) {
        for (final e in raw.whereType<Map>()) {
          recipes.add(Recipe.fromJson(e.cast<String, dynamic>()));
        }
      }
    }
    for (final path in index.levelFiles) {
      final text = await required(path);
      hashInput.write(text);
      levels.add(LevelDef.fromJson(_decodeMap(text, path)));
    }

    final balanceJson = <String, dynamic>{};
    for (final path in index.balanceFiles) {
      final text = await required(path);
      hashInput.write(text);
      balanceJson.addAll(_decodeMap(text, path));
    }
    final balance = index.balanceFiles.isEmpty
        ? MatchBalanceData.defaults()
        : MatchBalanceData.fromJson(balanceJson);

    final campaign = <String, List<String>>{};
    if (index.campaignFile != null) {
      final text = await required(index.campaignFile!);
      hashInput.write(text);
      final raw = _decodeMap(text, index.campaignFile!)['prerequisites'] as Map;
      for (final entry in raw.entries) {
        campaign[entry.key as String] =
            List.unmodifiable((entry.value as List).cast<String>());
      }
    }
    // Sprite inventories come from the sheet sidecars; a missing sidecar
    // leaves the sheet empty (rendering falls back to flat colors).
    final sheetSprites = <String, Set<String>>{};
    for (final sheet in index.sheets) {
      final names = <String>{};
      final sidecar = await readFile(sheet.index);
      if (sidecar != null) {
        final tilesMap = _tryDecodeMap(sidecar)?['tiles'];
        if (tilesMap is Map) {
          names.addAll(tilesMap.keys.map((k) => k.toString()));
        }
      }
      sheetSprites[sheet.name] = names;
    }

    final db = ContentDatabase._(
      index: index,
      balance: balance,
      campaign: Map.unmodifiable(campaign),
      tiles: TileRegistry(tiles),
      items: ItemRegistry(items),
      recipes: RecipeRegistry(recipes),
      levels: LevelRegistry(levels),
      sheetSprites: sheetSprites,
      contentHash: sha1
          .convert(utf8.encode(hashInput.toString()))
          .toString()
          .substring(0, 8),
    );

    final errors = ContentValidator.validate(db);
    if (errors.isNotEmpty) {
      throw ContentException('content validation failed', errors);
    }
    instance = db;
    return db;
  }

  static Map<String, dynamic> _decodeMap(String text, String path) {
    final decoded = _tryDecodeMap(text);
    if (decoded == null) {
      throw ContentException('invalid JSON object in $path');
    }
    return decoded;
  }

  static Map<String, dynamic>? _tryDecodeMap(String text) {
    try {
      final decoded = jsonDecode(text);
      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }
}
