import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/level/grid.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/game/level/level_loader.dart';
import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/recipes.dart';

void main() {
  test('drink items map to platable recipes and unique sprites', () {
    final drinks = <ItemKind, Map<String, String>>{
      ItemKind.coffee: {'id': 'coffee', 'sprite': 'drink_coffee'},
      ItemKind.latte: {'id': 'latte', 'sprite': 'drink_latte'},
      ItemKind.milkshake: {
        'id': 'milkshake',
        'sprite': 'drink_milkshake',
      },
      ItemKind.matchaLatte: {
        'id': 'matcha_latte',
        'sprite': 'drink_matcha_latte',
      },
    };
    for (final entry in drinks.entries) {
      expect(Item.ingredient(entry.key).spriteName, entry.value['sprite']);
      expect(Item.fromSpriteName(entry.value['sprite']!).kind, entry.key);
      expect(isPlatable(entry.key), isTrue);
      expect(Recipes.byId(entry.value['id']!).required, [entry.key]);
    }
  });

  test('Café Service has a complete drink bar workflow', () {
    final level = Levels.world1.firstWhere((l) => l.id == '1-6');
    final loaded = LevelLoader.load(level);

    expect(
      level.orderPool,
      containsAll(<String>['coffee', 'latte', 'milkshake', 'matcha_latte']),
    );
    expect(loaded.stations.where((s) => s.type == TileType.coffeeMachine),
        hasLength(1));
    expect(loaded.stations.where((s) => s.type == TileType.latteStation),
        hasLength(1));
    expect(loaded.stations.where((s) => s.type == TileType.milkshakeBlender),
        hasLength(1));
    expect(loaded.stations.where((s) => s.type == TileType.matchaStation),
        hasLength(1));
  });

  test('café atlas uses a packed 32px contract with drink bar props', () {
    final json = jsonDecode(File(
      'assets/images/tiles/cafe_dishes_tiles.json',
    ).readAsStringSync()) as Map<String, dynamic>;
    final tiles = (json['tiles'] as Map).cast<String, dynamic>();

    expect(json['tile_size'], 32);
    expect(json['columns'], greaterThanOrEqualTo(8));
    expect(json['image_width'], greaterThanOrEqualTo(256));
    expect(json['image_height'], greaterThanOrEqualTo(64));
    expect(
      tiles.keys,
      containsAll(<String>[
        'coffee_machine',
        'latte_station',
        'milkshake_blender',
        'matcha_station',
        'cup_stack',
        'pastry_case',
        'drink_crate_coffee',
        'drink_crate_latte',
        'drink_crate_milkshake',
        'drink_crate_matcha',
      ]),
    );
    expect(
        File('assets/images/tiles/cafe_dishes_tiles.png').existsSync(), isTrue);
  });

  test('café drink sprites have their own transparent 32px sheet', () {
    final json = jsonDecode(File(
      'assets/images/items/cafe_drinks.json',
    ).readAsStringSync()) as Map<String, dynamic>;
    final drinks = (json['tiles'] as Map).cast<String, dynamic>();

    expect(json['tile_size'], 32);
    expect(
      drinks.keys,
      containsAll(<String>[
        'drink_coffee',
        'drink_latte',
        'drink_milkshake',
        'drink_matcha_latte',
      ]),
    );
    expect(File('assets/images/items/cafe_drinks.png').existsSync(), isTrue);
  });
}
