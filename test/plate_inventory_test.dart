import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/game/systems/plate_inventory.dart';

void main() {
  test('stock is finite and dirty returns wait for manual washing', () {
    final inventory = PlateInventory(3);
    final ids = List.generate(3, (_) => inventory.takeClean()!);
    expect(inventory.takeClean(), isNull);
    expect(inventory.cleanCount, 0);
    expect(inventory.queueDirty(ids.first), isTrue);
    expect(inventory.queueDirty(ids.first), isFalse);
    expect(inventory.dirtyCount, 1);
    expect(inventory.cleanCount, 0);
    inventory.beginFrame();
    inventory.wash(10, 0, .5, 1);
    expect(inventory.progressAt(10), .5);
    expect(inventory.cleanCount, 0);
    inventory.beginFrame();
    inventory.wash(10, 1, .5, 1);
    expect(inventory.cleanCount, 1);
    expect(inventory.dirtyCount, 0);
    expect(inventory.total, 3);
  });

  test('two chefs cannot accelerate one washer or reserve one plate twice', () {
    final inventory = PlateInventory(2);
    inventory.queueDirty(inventory.takeClean()!);
    inventory.beginFrame();
    inventory.wash(10, 0, .3, 1);
    inventory.wash(10, 1, .3, 1);
    inventory.wash(11, 1, .3, 1);
    expect(inventory.progressAt(10), .3);
    expect(inventory.progressAt(11), 0);
    expect(inventory.washingCount, 1);
    expect(inventory.cleanCount, 1);
  });

  test('shared rack returns and snapshot preserve plate conservation', () {
    final inventory = PlateInventory(4);
    final id = inventory.takeClean()!;
    expect(inventory.returnClean(id), isTrue);
    expect(inventory.returnClean(id), isFalse);
    final dirty = inventory.takeClean()!;
    inventory.queueDirty(dirty);
    inventory.beginFrame();
    inventory.wash(4, 0, .25, 1);
    final mirror = PlateInventory.fromJson(inventory.toJson());
    expect(mirror.total, 4);
    expect(mirror.cleanCount, 3);
    expect(mirror.washingCount, 1);
    expect(mirror.progressAt(4), .25);
    expect(mirror.inUseCount, 0);
  });
}
