import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/level/level_def.dart';
import 'package:chaos_kitchen/game/level/level_loader.dart';
import 'package:chaos_kitchen/game/level/grid.dart';
import 'package:chaos_kitchen/game/recipes.dart';

void main() {
  test('new dish items expose the generated sprites and playable recipes', () {
    expect(Item.ingredient(ItemKind.ramen).spriteName, 'dish_ramen');
    expect(Item.ingredient(ItemKind.sushi).spriteName, 'dish_sushi');
    expect(Item.ingredient(ItemKind.pizza).spriteName, 'dish_pizza');

    expect(Recipes.byId('ramen'), same(Recipes.ramen));
    expect(Recipes.byId('sushi'), same(Recipes.sushi));
    expect(Recipes.byId('pizza'), same(Recipes.pizza));
    expect(isPlatable(ItemKind.ramen), isTrue);
    expect(isPlatable(ItemKind.sushi), isTrue);
    expect(isPlatable(ItemKind.pizza), isTrue);

    final platedRamen = Item.plate()..plateContents.add(ItemKind.ramen);
    expect(platedRamen.spriteName, 'dish_ramen');
  });

  test('Dishes Kitchen includes one source station for every new dish', () {
    final level = Levels.world1.firstWhere((l) => l.id == '1-5');
    final loaded = LevelLoader.load(level);

    expect(level.name, 'Dishes Kitchen');
    expect(loaded.grid.cols, 16);
    expect(loaded.grid.rows, 10);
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
    expect(level.orderPool, containsAll(<String>['ramen', 'sushi', 'pizza']));
  });
}
