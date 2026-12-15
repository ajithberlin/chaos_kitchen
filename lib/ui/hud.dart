import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/assets_manifest.dart';
import '../game/registry/content_database.dart';
import 'pixel_ui.dart';

/// Immutable snapshot pushed by the game every frame.
class HudState {
  const HudState({
    required this.score,
    required this.combo,
    required this.multiplier,
    required this.timeLeft,
    required this.duration,
    required this.orders,
    required this.message,
    required this.levelName,
    this.completedDishes = 0,
    this.dishTargets = const [],
    this.cleanPlates = 0,
    this.dirtyPlates = 0,
    this.difficulty = 'Normal',
  });

  factory HudState.empty() => const HudState(
        score: 0,
        combo: 0,
        multiplier: 1,
        timeLeft: 0,
        duration: 1,
        orders: [],
        message: '',
        levelName: '',
      );

  final int score;
  final int combo;
  final double multiplier;
  final double timeLeft;
  final double duration;
  final List<OrderView> orders;
  final String message;
  final String levelName;
  final int completedDishes;
  final List<int> dishTargets;
  final int cleanPlates;
  final int dirtyPlates;
  final String difficulty;
  int get nextTarget => dishTargets.firstWhere((t) => t > completedDishes,
      orElse: () => dishTargets.isEmpty ? 0 : dishTargets.last);
  String get serviceSummary =>
      'Served $completedDishes / $nextTarget · $difficulty';
  String get plateSummary => 'Plates: $cleanPlates clean · $dirtyPlates dirty';
}

class OrderView {
  const OrderView({
    required this.label,
    required this.icons,
    required this.fraction,
    this.dishIcon,
    this.reward,
  });

  final String label;
  final List<String> icons;
  final double fraction;
  final String? dishIcon;
  final int? reward;

  /// Finished dish sprite for the header/plate preview.
  String get resolvedDishIcon {
    if (dishIcon != null && dishIcon!.isNotEmpty) return dishIcon!;
    final recipe = ContentDatabase.instance?.recipes.all
        .where((r) => r.label == label)
        .firstOrNull;
    return recipe?.dishSpriteName ?? defaultDishIconFor(label);
  }

  /// Score points for the recipe badge.
  int get resolvedReward {
    if (reward != null && reward! > 0) return reward!;
    final recipe = ContentDatabase.instance?.recipes.all
        .where((r) => r.label == label)
        .firstOrNull;
    return recipe?.baseScore ?? defaultRewardFor(label);
  }

  /// Required ingredients to prepare (excludes redundant plate_empty).
  List<String> get ingredientIcons {
    final list = icons.where((i) => i != 'plate_empty').toList();
    if (list.isNotEmpty) return list;
    return defaultIngredientsFor(label);
  }

  static String defaultDishIconFor(String label) {
    switch (label.toLowerCase()) {
      case 'salad':
        return 'plate_salad';
      case 'burger':
        return 'plate_burger';
      case 'deluxe':
        return 'plate_full';
      case 'ramen':
        return 'dish_ramen';
      case 'sushi':
        return 'dish_sushi';
      case 'pizza':
        return 'dish_pizza';
      case 'coffee':
        return 'drink_coffee';
      case 'latte':
        return 'drink_latte';
      case 'milkshake':
        return 'drink_milkshake';
      case 'matcha latte':
      case 'matcha_latte':
        return 'drink_matcha_latte';
      default:
        return 'plate_empty';
    }
  }

  static int defaultRewardFor(String label) {
    switch (label.toLowerCase()) {
      case 'salad':
        return 40;
      case 'burger':
        return 70;
      case 'deluxe':
        return 110;
      case 'ramen':
        return 65;
      case 'sushi':
        return 75;
      case 'pizza':
        return 85;
      case 'coffee':
        return 55;
      case 'latte':
        return 65;
      case 'milkshake':
        return 75;
      case 'matcha latte':
      case 'matcha_latte':
        return 80;
      default:
        return 50;
    }
  }

  static List<String> defaultIngredientsFor(String label) {
    switch (label.toLowerCase()) {
      case 'salad':
        return const ['tomato_chopped'];
      case 'burger':
        return const ['bun', 'patty_cooked'];
      case 'deluxe':
        return const ['bun', 'patty_cooked', 'tomato_chopped'];
      case 'ramen':
        return const ['dish_ramen'];
      case 'sushi':
        return const ['dish_sushi'];
      case 'pizza':
        return const ['dish_pizza'];
      case 'coffee':
        return const ['drink_coffee'];
      case 'latte':
        return const ['drink_latte'];
      case 'milkshake':
        return const ['drink_milkshake'];
      case 'matcha latte':
      case 'matcha_latte':
        return const ['drink_matcha_latte'];
      default:
        return const [];
    }
  }
}

enum KitchenHudLayout {
  wide(98),
  stacked(100),
  inline(62);

  const KitchenHudLayout(this.height);

  final double height;
}

/// Flutter overlay HUD: a ticket rail for orders and compact service telemetry.
class KitchenHud extends StatefulWidget {
  const KitchenHud({
    super.key,
    required this.state,
    this.layout,
    this.roomRole,
    this.playArea,
  });

  final ValueListenable<HudState> state;
  final KitchenHudLayout? layout;
  final String? roomRole;
  final Rect? playArea;

  @override
  State<KitchenHud> createState() => _KitchenHudState();
}

class _KitchenHudState extends State<KitchenHud> {
  AssetManifest? _manifest;

  @override
  void initState() {
    super.initState();
    final db = ContentDatabase.instance;
    if (db == null) return;
    AssetManifest.load(db).then((m) {
      if (mounted) setState(() => _manifest = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HudState>(
      valueListenable: widget.state,
      builder: (context, s, _) {
        final area = widget.playArea;
        return Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: SafeArea(
                bottom: false,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final layout = widget.layout ??
                        (constraints.maxWidth < 744
                            ? KitchenHudLayout.stacked
                            : KitchenHudLayout.wide);
                    final compact = layout != KitchenHudLayout.wide;
                    return Padding(
                      padding: EdgeInsets.fromLTRB(compact ? 8 : 12,
                          compact ? 8 : 10, compact ? 8 : 12, 0),
                      child: compact
                          ? _compactHud(s,
                              inline: layout == KitchenHudLayout.inline)
                          : _wideHud(s),
                    );
                  },
                ),
              ),
            ),
            if (s.message.isNotEmpty)
              if (area == null)
                Center(child: _feedback(s.message))
              else
                Positioned.fromRect(
                  rect: area,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: _feedback(s.message),
                  ),
                ),
          ],
        );
      },
    );
  }

  Widget _feedback(String message) => IgnorePointer(
        child: PixelPanel(
          color: KitchenPalette.ink.withValues(alpha: .9),
          borderColor: KitchenPalette.butter,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: KitchenPalette.cream,
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );

  Widget _wideHud(HudState s) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetricPanel(
          label: 'SERVED',
          value: '${s.completedDishes} / ${s.nextTarget}',
          footer: '${s.score} points',
          accent: KitchenPalette.butter,
          width: 142,
        ),
        const SizedBox(width: 10),
        if (s.combo > 0) ...[
          _MetricPanel(
            label: 'COMBO',
            value: 'x${s.multiplier.toStringAsFixed(1)}',
            accent: KitchenPalette.ember,
            width: 112,
            footer: '${s.combo} clean orders',
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 5),
                child: Text(
                  [
                    s.serviceSummary,
                    s.plateSummary,
                    if (widget.roomRole != null) widget.roomRole!
                  ].join('   '),
                  style: const TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              _OrderRail(orders: s.orders, manifest: _manifest),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _TimerPanel(state: s),
      ],
    );
  }

  Widget _compactHud(HudState s, {required bool inline}) {
    final orders = SizedBox(
      height: _OrderCard.compactHeight,
      child: _OrderRail(orders: s.orders, manifest: _manifest, compact: true),
    );
    final status = _compactStatus(s);
    if (inline) {
      return LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            SizedBox(
                width: math.min(244, constraints.maxWidth * .44),
                child: status),
            const SizedBox(width: 8),
            Expanded(child: orders),
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [status, const SizedBox(height: 5), orders],
    );
  }

  Widget _compactStatus(HudState s) {
    final urgent = s.timeLeft < 20;
    final timerColor = urgent ? KitchenPalette.tomato : KitchenPalette.mint;
    Widget stat(String text, Color color, {double size = 11}) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            style: TextStyle(
              color: color,
              fontFamily: 'monospace',
              fontSize: size,
              fontWeight: FontWeight.w800,
            ),
          ),
        );

    return SizedBox(
      height: 33,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: KitchenPalette.inkSoft,
          border:
              Border.all(color: KitchenPalette.smoke.withValues(alpha: .34)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                        child: stat(
                            'Served ${s.completedDishes}/${s.nextTarget}',
                            KitchenPalette.butter)),
                    Flexible(
                        child: stat(widget.roomRole ?? s.difficulty,
                            KitchenPalette.smoke,
                            size: 9)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                        child: stat(
                            '${s.cleanPlates} clean', KitchenPalette.cream)),
                    Flexible(
                        child: stat(
                            '${s.dirtyPlates} dirty', KitchenPalette.smoke,
                            size: 9)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 44,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Semantics(
                        label: 'Time left',
                        child: stat(_fmtTime(s.timeLeft), timerColor, size: 14),
                      ),
                    ),
                    const SizedBox(height: 2),
                    PixelMeter(
                      value: s.duration <= 0 ? 0 : s.timeLeft / s.duration,
                      color: timerColor,
                      height: 3,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _fmtTime(double t) {
    final secs = t.ceil();
    return '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
  }

  static Widget _sheetIcon(
      IndexedSpriteSheet? sheet, String name, double size) {
    if (sheet == null || sheet.image == null || !sheet.has(name)) {
      return SizedBox(width: size, height: size);
    }
    return CustomPaint(
      size: Size.square(size),
      painter: _SheetIconPainter(sheet, name),
    );
  }
}

class _MetricPanel extends StatelessWidget {
  const _MetricPanel({
    required this.label,
    required this.value,
    required this.accent,
    this.footer,
    this.width = 132,
  });

  final String label;
  final String value;
  final Color accent;
  final String? footer;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 62,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PixelFrame(fill: KitchenPalette.inkSoft, border: accent),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: accent,
                    fontFamily: 'monospace',
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (footer != null)
                  Text(
                    footer!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: KitchenPalette.smoke,
                      fontFamily: 'monospace',
                      fontSize: 6,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerPanel extends StatelessWidget {
  const _TimerPanel({required this.state});

  final HudState state;

  @override
  Widget build(BuildContext context) {
    final urgent = state.timeLeft < 20;
    final accent = urgent ? KitchenPalette.tomato : KitchenPalette.mint;
    return SizedBox(
      width: 128,
      height: 62,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PixelFrame(fill: KitchenPalette.inkSoft, border: accent),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 5, 14, 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'TIME LEFT',
                  style: TextStyle(
                    color: accent,
                    fontFamily: 'monospace',
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _KitchenHudState._fmtTime(state.timeLeft),
                  style: TextStyle(
                    color:
                        urgent ? KitchenPalette.tomato : KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                PixelMeter(
                    value: state.duration <= 0
                        ? 0
                        : state.timeLeft / state.duration,
                    color: accent,
                    height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderRail extends StatelessWidget {
  const _OrderRail({
    required this.orders,
    required this.manifest,
    this.compact = false,
  });

  final List<OrderView> orders;
  final AssetManifest? manifest;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return PixelPanel(
        color: KitchenPalette.ink.withValues(alpha: 0.68),
        borderColor: const Color(0x445C5875),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: const Text(
          'No tickets yet — get your station ready.',
          style: TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = compact ? 6.0 : 8.0;
        final columns =
            math.max(1, (constraints.maxWidth + gap) ~/ (118 + gap));
        final width = compact
            ? (constraints.maxWidth - (columns - 1) * gap) / columns
            : 158.0;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: gap,
            children: [
              for (final view in orders)
                _OrderCard(
                  view: view,
                  manifest: manifest,
                  compact: compact,
                  width: width,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.view,
    required this.manifest,
    required this.compact,
    required this.width,
  });

  static const compactHeight = 54.0;
  final OrderView view;
  final AssetManifest? manifest;
  final bool compact;
  final double width;

  @override
  Widget build(BuildContext context) {
    final urgent = view.fraction < 0.25;
    final warning = view.fraction < 0.5;
    final meterColor = urgent
        ? KitchenPalette.tomato
        : (warning ? KitchenPalette.butter : const Color(0xFF00ab84));

    final ingredients = view.ingredientIcons;
    final isCompactIngredients = ingredients.length >= 3;
    final ingredientSize =
        compact ? 15.0 : (isCompactIngredients ? 18.0 : 20.0);
    final ingredientSpacing = compact || isCompactIngredients ? 2.0 : 3.0;
    final dishSize = compact ? 19.0 : 26.0;
    final height = compact ? compactHeight : 70.0;
    final ingredientChips = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ingredientSpacing,
      children: [
        for (final ingredient in ingredients)
          Container(
            width: ingredientSize,
            height: ingredientSize,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(3.5),
              border: Border.all(color: const Color(0xFFDECBAC), width: 0.8),
            ),
            alignment: Alignment.center,
            child: _KitchenHudState._sheetIcon(
              manifest?.spriteSheetFor(ingredient),
              ingredient,
              ingredientSize - 4,
            ),
          ),
      ],
    );

    return Semantics(
      label: '${view.label} order, ${view.resolvedReward} points',
      container: true,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PixelSticker(
              source: PixelStickers.ticket,
              size: Size(width, height),
            ),
            Padding(
              padding: compact
                  ? EdgeInsets.fromLTRB(width * .25 + 2, 6, 9, 6)
                  : const EdgeInsets.fromLTRB(40, 9, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- Header Row: Dish Name & Score Bounty Badge ---
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              view.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: KitchenPalette.ink,
                                fontFamily: 'monospace',
                                fontSize: compact ? 9 : 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: compact ? 0 : 0.5,
                              ),
                            )),
                      ),
                      SizedBox(width: compact ? 2 : 4),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: compact ? 2 : 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: KitchenPalette.ink,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: urgent
                                ? KitchenPalette.tomato
                                : KitchenPalette.butter.withValues(alpha: 0.5),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '+${view.resolvedReward}',
                          style: TextStyle(
                            color: urgent
                                ? KitchenPalette.tomato
                                : KitchenPalette.butter,
                            fontFamily: 'monospace',
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // --- Body Row: Finished Dish Preview + Required Ingredients ---
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Plated Dish Preview Box
                      Container(
                        width: dishSize,
                        height: dishSize,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6EAD2),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: const Color(0xFFD4B88E),
                            width: 1,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x18000000),
                              offset: Offset(0, 1),
                              blurRadius: 1,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: _KitchenHudState._sheetIcon(
                          manifest?.spriteSheetFor(view.resolvedDishIcon),
                          view.resolvedDishIcon,
                          dishSize - 4,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 3),
                        child: Text(
                          ':',
                          style: TextStyle(
                            color: Color(0xFFB89B7A),
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      // Ingredient Chips
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: ingredientChips,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // --- Customer Patience / Timer Progress Meter ---
                  Container(
                    height: 5,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2e1738),
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(
                        color: urgent
                            ? KitchenPalette.tomato
                            : const Color(0xFF5A493B),
                        width: 0.8,
                      ),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: view.fraction.clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: meterColor,
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws one named cell of an [IndexedSpriteSheet].
class _SheetIconPainter extends CustomPainter {
  _SheetIconPainter(this.sheet, this.name);

  final IndexedSpriteSheet sheet;
  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    final image = sheet.image;
    final srcPos = sheet.rects[name];
    if (image == null || srcPos == null) return;
    final src = Rect.fromLTWH(
      srcPos.x,
      srcPos.y,
      sheet.cellSize.toDouble(),
      sheet.cellSize.toDouble(),
    );
    final dst = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawImageRect(
        image, src, dst, Paint()..filterQuality = FilterQuality.none);
  }

  @override
  bool shouldRepaint(_SheetIconPainter oldDelegate) =>
      oldDelegate.name != name || oldDelegate.sheet != sheet;
}
