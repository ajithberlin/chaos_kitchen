import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chaos_kitchen/ui/hud.dart';
import 'package:chaos_kitchen/ui/pixel_ui.dart';

void main() {
  testWidgets('renders redesigned order tickets with reward, dish, ingredients, and meter',
      (WidgetTester tester) async {
    final repaintKey = GlobalKey();

    final state = ValueNotifier<HudState>(
      const HudState(
        score: 340,
        combo: 3,
        multiplier: 1.5,
        timeLeft: 69,
        duration: 120,
        orders: [
          OrderView(
            label: 'Salad',
            icons: ['tomato_chopped'],
            fraction: 0.85,
            dishIcon: 'plate_salad',
            reward: 40,
          ),
          OrderView(
            label: 'Burger',
            icons: ['bun', 'patty_cooked'],
            fraction: 0.45,
            dishIcon: 'plate_burger',
            reward: 70,
          ),
          OrderView(
            label: 'Deluxe',
            icons: ['bun', 'patty_cooked', 'tomato_chopped'],
            fraction: 0.18,
            dishIcon: 'plate_full',
            reward: 110,
          ),
        ],
        message: '',
        levelName: 'First Shift',
      ),
    );

    tester.view.physicalSize = const Size(1000, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFFE2C9A5),
          body: RepaintBoundary(
            key: repaintKey,
            child: KitchenHud(state: state),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('Salad'), findsOneWidget);
    expect(find.text('Burger'), findsOneWidget);
    expect(find.text('Deluxe'), findsOneWidget);
    expect(find.text('+40'), findsOneWidget);
    expect(find.text('+70'), findsOneWidget);
    expect(find.text('+110'), findsOneWidget);
    expect(find.byType(PixelSticker), findsNWidgets(3));

    // Verify Semantics labels
    expect(
      find.byWidgetPredicate((w) =>
          w is Semantics && w.properties.label == 'Salad order, 40 points'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) =>
          w is Semantics && w.properties.label == 'Burger order, 70 points'),
      findsOneWidget,
    );
    // Verify positioning: label text sits safely inside the paper area (> 38px from ticket left)
    final firstTicketLeft = tester.getTopLeft(find.byType(PixelSticker).first).dx;
    final saladLeft = tester.getTopLeft(find.text('Salad')).dx;
    expect(saladLeft - firstTicketLeft, greaterThanOrEqualTo(38.0));

    // Verify meter has finite, positive width (no zero-width collapse bug)
    final fractionBoxes = tester.widgetList<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(fractionBoxes, isNotEmpty);
    for (final box in fractionBoxes) {
      expect(box.widthFactor, isNotNull);
      expect(box.widthFactor!, greaterThan(0.0));
      expect(box.widthFactor!, lessThanOrEqualTo(1.0));
    }
  });

  test('OrderView automatic fallbacks and ingredient resolution', () {
    // Single-ingredient recipe with plate_empty in legacy list
    const saladView = OrderView(
      label: 'Salad',
      icons: ['plate_empty', 'tomato_chopped'],
      fraction: 0.9,
    );
    expect(saladView.resolvedDishIcon, 'plate_salad');
    expect(saladView.resolvedReward, 40);
    expect(saladView.ingredientIcons, ['tomato_chopped']);

    // Multi-ingredient recipe
    const burgerView = OrderView(
      label: 'Burger',
      icons: ['plate_empty', 'bun', 'patty_cooked'],
      fraction: 0.4,
    );
    expect(burgerView.resolvedDishIcon, 'plate_burger');
    expect(burgerView.resolvedReward, 70);
    expect(burgerView.ingredientIcons, ['bun', 'patty_cooked']);

    // Deluxe 3-ingredient recipe
    const deluxeView = OrderView(
      label: 'Deluxe',
      icons: ['bun', 'patty_cooked', 'tomato_chopped'],
      fraction: 0.15,
    );
    expect(deluxeView.resolvedDishIcon, 'plate_full');
    expect(deluxeView.resolvedReward, 110);
    expect(deluxeView.ingredientIcons, ['bun', 'patty_cooked', 'tomato_chopped']);

    // Cafe drink recipe
    const coffeeView = OrderView(
      label: 'Coffee',
      icons: ['drink_coffee'],
      fraction: 0.5,
    );
    expect(coffeeView.resolvedDishIcon, 'drink_coffee');
    expect(coffeeView.resolvedReward, 55);
    expect(coffeeView.ingredientIcons, ['drink_coffee']);
  });
}
