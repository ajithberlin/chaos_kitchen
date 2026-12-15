import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/level/level_loader.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';

void main() {
  test('Moonbeam Café is a playable dish-focused level', () {
    final level = ContentDatabase.instance!.levels.byId('1-6');
    final loaded = LevelLoader.load(level);

    expect(level.name, 'Moonbeam Café');
    expect(level.tileset, 'cafe');
    expect(loaded.grid.cols, 24);
    expect(loaded.grid.rows, 16);
    expect(
      loaded.grid.walkable(loaded.p1Spawn[0], loaded.p1Spawn[1]),
      isTrue,
    );
    expect(
      loaded.grid.walkable(loaded.p2Spawn[0], loaded.p2Spawn[1]),
      isTrue,
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'dish_crate_ramen'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'dish_crate_sushi'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'dish_crate_pizza'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'dish_rack'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'serving_window'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'plating_counter'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'serving_cloche'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'sauce_tray'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'coffee_machine'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'latte_station'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'milkshake_blender'),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.tileDef.id == 'matcha_station'),
      hasLength(1),
    );
    expect(loaded.grid.at(4, 1), 'menu_board');
    expect(loaded.grid.at(11, 1), 'pastry_case');
    expect(loaded.grid.at(3, 8), 'table');
    expect(loaded.grid.at(7, 12), 'oven');
    expect(
      level.orderPool,
      containsAll(<String>[
        'coffee',
        'latte',
        'milkshake',
        'matcha_latte',
        'ramen',
        'sushi',
        'pizza',
      ]),
    );
  });

  test('café dish tileset has a complete 32px semantic contract', () {
    final json = jsonDecode(File(
      'assets/images/tiles/cafe_dishes_tiles.json',
    ).readAsStringSync()) as Map<String, dynamic>;
    final tiles = (json['tiles'] as Map).cast<String, dynamic>();

    expect(json['tile_size'], 32);
    expect(
        tiles.keys,
        containsAll(<String>[
          'floor_a',
          'floor_b',
          'wall',
          'counter',
          'coffee_machine',
          'latte_station',
          'milkshake_blender',
          'matcha_station',
          'cup_stack',
          'pastry_case',
          'dish_rack',
          'dish_crate_ramen',
          'dish_crate_sushi',
          'dish_crate_pizza',
          'plating_counter',
          'serving_cloche',
          'sauce_tray',
          'serving_window',
          'register',
          'menu_board',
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
        ]));
    expect(
      File('assets/images/tiles/cafe_dishes_tiles.png').existsSync(),
      isTrue,
    );
  });
}
