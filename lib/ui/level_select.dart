import 'package:flutter/material.dart';

import '../game/level/level_def.dart';
import '../game/registry/content_database.dart';
import 'game_screen.dart';
import 'pixel_ui.dart';

String levelArtAsset(LevelDef level) {
  switch (level.id) {
    case '1-1':
      return 'assets/images/ui/generated/levels/world1_1_first_shift.png';
    case '1-2':
      return 'assets/images/ui/generated/levels/world1_2_lunch_rush.png';
    case '1-3':
      return 'assets/images/ui/generated/levels/world1_3_hot_kitchen.png';
    case '1-4':
      return 'assets/images/ui/generated/levels/world1_4_double_shift.png';
    case '1-5':
      return 'assets/images/ui/generated/levels/world1_5_dishes_kitchen.png';
    case '1-6':
      return 'assets/images/ui/generated/levels/world1_6_cafe_service.png';
    case '1-Boss':
      return 'assets/images/ui/generated/levels/world1_boss_dinner_inferno.png';
    default:
      return 'assets/images/ui/generated/levels/world1_1_first_shift.png';
  }
}

/// In-memory progression (stars per level + unlock count).
class Progress {
  static final Map<String, int> stars = {};
  static int unlocked = 1;

  static void record(LevelDef level, int starCount, List<LevelDef> all) {
    final prev = stars[level.id] ?? 0;
    if (starCount > prev) stars[level.id] = starCount;
    final idx = all.indexWhere((l) => l.id == level.id);
    if (idx >= 0 && idx + 2 > unlocked) {
      unlocked = (idx + 2).clamp(1, all.length);
    }
  }
}

/// World 1 progression board for local solo or couch co-op.
///
/// The board itself is fixed to the landscape viewport. Only the shift rail
/// scrolls horizontally, which keeps the world summary and navigation in
/// place while every level remains reachable.
class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  Widget build(BuildContext context) {
    final levels = ContentDatabase.instance!.levels.all;
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxWidth < 900 || constraints.maxHeight < 560;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 18 : 42,
                18,
                compact ? 18 : 42,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(context, compact),
                  SizedBox(height: compact ? 14 : 22),
                  Expanded(
                    child: compact
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: constraints.maxHeight < 500 ? 126 : 154,
                                child: const _WorldSummary(compact: true),
                              ),
                              const SizedBox(height: 14),
                              Expanded(
                                child: _LevelRail(
                                  levels: levels,
                                  playerCount: playerCount,
                                  compact: true,
                                ),
                              ),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(
                                width: 292,
                                child: _WorldSummary(),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: _LevelRail(
                                  levels: levels,
                                  playerCount: playerCount,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool compact) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back to title',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
          color: KitchenPalette.cream,
          style: IconButton.styleFrom(
            backgroundColor: KitchenPalette.inkSoft,
            side: const BorderSide(color: Color(0x55FFF1D0)),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
          ),
        ),
        const SizedBox(width: 14),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'WORLD 1',
              style: TextStyle(
                color: KitchenPalette.butter,
                fontFamily: 'monospace',
                fontSize: 23,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
              ),
            ),
            SizedBox(height: 3),
            Text(
              'SERVICE BOARD',
              style: TextStyle(
                color: KitchenPalette.cream,
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.7,
              ),
            ),
          ],
        ),
        const Spacer(),
        if (!compact)
          const Text(
            'LOCAL SHIFT',
            style: TextStyle(
              color: KitchenPalette.smoke,
              fontFamily: 'monospace',
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        const SizedBox(width: 10),
        _PlayerCountBadge(playerCount: playerCount),
      ],
    );
  }
}

class _WorldSummary extends StatelessWidget {
  const _WorldSummary({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final earned =
        Progress.stars.values.fold<int>(0, (sum, value) => sum + value);
    final maxStars = ContentDatabase.instance!.levels.all.length * 3;
    return PixelPanel(
      color: KitchenPalette.inkSoft,
      borderColor: KitchenPalette.ember.withValues(alpha: 0.5),
      padding: EdgeInsets.all(compact ? 14 : 18),
      child: compact
          ? _compactSummary(earned, maxStars)
          : _wideSummary(earned, maxStars),
    );
  }

  Widget _compactSummary(int earned, int maxStars) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kitchen district',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: KitchenPalette.cream,
                  fontFamily: 'monospace',
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'The neighborhood is hungry. Build your streak one order at a time.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: KitchenPalette.smoke,
                  fontFamily: 'monospace',
                  fontSize: 9,
                  height: 1.3,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  const Text(
                    'STARS',
                    style: TextStyle(
                      color: KitchenPalette.butter,
                      fontFamily: 'monospace',
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$earned / $maxStars',
                    style: const TextStyle(
                      color: KitchenPalette.cream,
                      fontFamily: 'monospace',
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              PixelMeter(
                value: maxStars == 0 ? 0 : earned / maxStars,
                color: KitchenPalette.butter,
                height: 5,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 92,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Image.asset(
                  'assets/images/ui/generated/chaos_kitchen_chef_sticker_v2.png',
                  key: const ValueKey('level-select-sticker'),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.none,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'BEST RUN',
                style: TextStyle(
                  color: KitchenPalette.mint,
                  fontFamily: 'monospace',
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
              Text(
                '$earned stars earned',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: KitchenPalette.cream,
                  fontFamily: 'monospace',
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _wideSummary(int earned, int maxStars) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Text(
                'Kitchen district',
                style: TextStyle(
                  color: KitchenPalette.cream,
                  fontFamily: 'monospace',
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Image.asset(
              'assets/images/ui/generated/chaos_kitchen_chef_sticker_v2.png',
              key: const ValueKey('level-select-sticker'),
              width: 86,
              height: 92,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
            ),
          ],
        ),
        const SizedBox(height: 2),
        const Text(
          'The first neighborhood is hungry. Build your streak one perfect order at a time.',
          style: TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            const Text(
              'STARS',
              style: TextStyle(
                color: KitchenPalette.butter,
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            const Spacer(),
            Text(
              '$earned / $maxStars',
              style: const TextStyle(
                color: KitchenPalette.cream,
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        PixelMeter(
          value: maxStars == 0 ? 0 : earned / maxStars,
          color: KitchenPalette.butter,
        ),
        const SizedBox(height: 22),
        const Text(
          'BEST RUN',
          style: TextStyle(
            color: KitchenPalette.mint,
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const PixelSticker(source: PixelStickers.star, size: Size(44, 44)),
            const SizedBox(width: 8),
            Text(
              '$earned stars earned',
              style: const TextStyle(
                color: KitchenPalette.cream,
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const Text(
          'Select a shift to clock in',
          style: TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }
}

class _PlayerCountBadge extends StatelessWidget {
  const _PlayerCountBadge({required this.playerCount});

  final int playerCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: KitchenPalette.mint.withValues(alpha: 0.16),
        border: Border.all(color: KitchenPalette.mint.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '${playerCount}P',
        style: const TextStyle(
          color: KitchenPalette.mint,
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _LevelRail extends StatelessWidget {
  const _LevelRail({
    required this.levels,
    required this.playerCount,
    this.compact = false,
  });

  final List<LevelDef> levels;
  final int playerCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final listHeight =
            (constraints.maxHeight - 32).clamp(130.0, 240.0).toDouble();
        final cardHeight = listHeight
            .clamp(
              compact ? 148.0 : 174.0,
              compact ? 198.0 : 224.0,
            )
            .toDouble();
        final verticalInset =
            ((listHeight - cardHeight) / 2).clamp(0.0, 100.0).toDouble();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text(
                  'SHIFTS',
                  style: TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.swipe_rounded,
                  color: KitchenPalette.smoke,
                  size: compact ? 15 : 17,
                ),
                const SizedBox(width: 5),
                Text(
                  'DRAG TO EXPLORE',
                  style: TextStyle(
                    color: KitchenPalette.smoke,
                    fontFamily: 'monospace',
                    fontSize: compact ? 8 : 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding:
                    EdgeInsets.fromLTRB(2, verticalInset, 8, verticalInset),
                itemCount: levels.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, index) => SizedBox(
                  width: compact ? 210 : 248,
                  height: cardHeight,
                  child: _LevelCard(
                    level: levels[index],
                    index: index,
                    playerCount: playerCount,
                    height: cardHeight,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LevelCard extends StatefulWidget {
  const _LevelCard({
    required this.level,
    required this.index,
    required this.playerCount,
    required this.height,
  });

  final LevelDef level;
  final int index;
  final int playerCount;
  final double height;

  @override
  State<_LevelCard> createState() => _LevelCardState();
}

class _LevelCardState extends State<_LevelCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final locked = widget.index >= Progress.unlocked;
    final starCount = Progress.stars[widget.level.id] ?? 0;
    final activeColor =
        widget.level.isBoss ? KitchenPalette.tomato : KitchenPalette.ember;
    final child = Semantics(
      button: !locked,
      enabled: !locked,
      label:
          '${widget.level.id} ${widget.level.name}${locked ? ', locked' : ''}',
      child: MouseRegion(
        cursor: locked ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: locked
              ? null
              : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GameScreen(
                        level: widget.level,
                        playerCount: widget.playerCount,
                      ),
                    ),
                  ),
          child: Transform.translate(
            offset: Offset(0, _hovered && !locked ? -4 : 0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 130),
              height: widget.height,
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
              decoration: BoxDecoration(
                color: locked
                    ? KitchenPalette.ink.withValues(alpha: 0.68)
                    : KitchenPalette.inkRaised,
                border: Border.all(
                    color: locked
                        ? const Color(0x445C5875)
                        : activeColor.withValues(alpha: _hovered ? 0.95 : 0.65),
                    width: 2),
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0x990B0A16),
                    offset: Offset(0, _hovered && !locked ? 8 : 5),
                    blurRadius: 0,
                  ),
                  if (_hovered && !locked)
                    BoxShadow(
                        color: activeColor.withValues(alpha: 0.22),
                        blurRadius: 18),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -2,
                    right: -6,
                    width: widget.level.isBoss ? 124 : 116,
                    height: 84,
                    child: IgnorePointer(
                      child: _FloatingLevelArt(
                        key: ValueKey('level-art-${widget.level.id}'),
                        asset: levelArtAsset(widget.level),
                        opacity: locked ? 0.3 : 0.96,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            widget.level.id,
                            style: TextStyle(
                              color: activeColor,
                              fontFamily: 'monospace',
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Spacer(),
                          if (widget.level.isBoss)
                            const Text(
                              'BOSS',
                              style: TextStyle(
                                color: KitchenPalette.tomato,
                                fontFamily: 'monospace',
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: EdgeInsets.only(
                          right: widget.level.isBoss ? 0 : 76,
                        ),
                        child: Text(
                          widget.level.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: KitchenPalette.cream,
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: EdgeInsets.only(
                          right: widget.level.isBoss ? 0 : 76,
                        ),
                        child: Text(
                          '${widget.level.duration.ceil()} SEC  /  ${widget.level.tileset.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: KitchenPalette.smoke,
                            fontFamily: 'monospace',
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          for (var star = 0; star < 3; star++)
                            Padding(
                              padding: const EdgeInsets.only(right: 3),
                              child: Icon(
                                star < starCount
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                color: star < starCount
                                    ? KitchenPalette.butter
                                    : KitchenPalette.smoke
                                        .withValues(alpha: 0.5),
                                size: 17,
                              ),
                            ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                starCount == 0
                                    ? 'not clocked'
                                    : '$starCount / 3 stars',
                                style: const TextStyle(
                                  color: KitchenPalette.smoke,
                                  fontFamily: 'monospace',
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (locked)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: KitchenPalette.ink.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.lock_rounded,
                                color: KitchenPalette.smoke, size: 25),
                            SizedBox(height: 6),
                            Text(
                              'LOCKED',
                              style: TextStyle(
                                color: KitchenPalette.smoke,
                                fontFamily: 'monospace',
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Opacity(opacity: locked ? 0.72 : 1, child: child);
  }
}

class _FloatingLevelArt extends StatefulWidget {
  const _FloatingLevelArt({super.key, required this.asset, this.opacity = 1});

  final String asset;
  final double opacity;

  @override
  State<_FloatingLevelArt> createState() => _FloatingLevelArtState();
}

class _FloatingLevelArtState extends State<_FloatingLevelArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _offset = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0, end: -3),
        weight: 0.5,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -3, end: 0),
        weight: 0.5,
      ),
    ]).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reducedMotion) {
      _controller.stop();
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _offset,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, _offset.value),
        child: child,
      ),
      child: Opacity(
        opacity: widget.opacity,
        child: Image.asset(
          widget.asset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.none,
        ),
      ),
    );
  }
}
