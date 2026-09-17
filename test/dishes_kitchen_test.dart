import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/components/item.dart';
import 'package:chaos_kitchen/game/level/level_loader.dart';
import 'package:chaos_kitchen/game/registry/content_database.dart';

void main() {
  test('new dish items expose the generated sprites and playable recipes', () {
    final db = ContentDatabase.instance!;

    expect(Item.ingredient('ramen').spriteName, 'dish_ramen');
    expect(Item.ingredient('sushi').spriteName, 'dish_sushi');
    expect(Item.ingredient('pizza').spriteName, 'dish_pizza');

    expect(db.recipes.byId('ramen').id, 'ramen');
    expect(db.recipes.byId('sushi').id, 'sushi');
    expect(db.recipes.byId('pizza').id, 'pizza');
    expect(db.items.byId('ramen').platable, isTrue);
    expect(db.items.byId('sushi').platable, isTrue);
    expect(db.items.byId('pizza').platable, isTrue);

    final platedRamen = Item.plate()..plateContents.add('ramen');
    expect(platedRamen.spriteName, 'dish_ramen');
  });

  test('Dishes Kitchen includes one source station for every new dish', () {
    final db = ContentDatabase.instance!;
    final level = db.levels.byId('1-5');
    final loaded = LevelLoader.load(level);

    expect(level.name, 'Dishes Kitchen');
    expect(loaded.grid.cols, 16);
    expect(loaded.grid.rows, 10);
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
    expect(level.orderPool, containsAll(<String>['ramen', 'sushi', 'pizza']));
  });
}
