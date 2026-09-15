import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/level/grid.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/game/level/level_loader.dart';

void main() {
  test('Café Service is a playable dish-focused level', () {
    final level = Levels.world1.firstWhere((l) => l.id == '1-6');
    final loaded = LevelLoader.load(level);

    expect(level.name, 'Café Service');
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
      loaded.stations.where((s) => s.type == TileType.dishCrateRamen),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.dishCrateSushi),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.dishCratePizza),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.dishRack),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.servingWindow),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.platingCounter),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.servingCloche),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.sauceTray),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.coffeeMachine),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.latteStation),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.milkshakeBlender),
      hasLength(1),
    );
    expect(
      loaded.stations.where((s) => s.type == TileType.matchaStation),
      hasLength(1),
    );
    expect(loaded.grid.at(4, 1), TileType.menuBoard);
    expect(loaded.grid.at(11, 1), TileType.pastryCase);
    expect(loaded.grid.at(3, 8), TileType.table);
    expect(loaded.grid.at(7, 12), TileType.oven);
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
