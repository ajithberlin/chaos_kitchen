import 'package:flutter/material.dart';

import '../game/level/level_def.dart';
import 'game_screen.dart';
import 'pixel_ui.dart';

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
class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  Widget build(BuildContext context) {
    const levels = Levels.world1;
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
                  const SizedBox(height: 22),
                  Expanded(
                    child: compact
                        ? ListView(
                            padding: const EdgeInsets.only(bottom: 8),
                            children: [
                              const _WorldSummary(compact: true),
                              const SizedBox(height: 18),
                              _LevelGrid(
                                levels: levels,
                                playerCount: playerCount,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                              ),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(
                                width: 260,
                                child: SingleChildScrollView(
                                  child: _WorldSummary(),
                                ),
                              ),
                              const SizedBox(width: 26),
                              Expanded(
                                  child: _LevelGrid(
                                      levels: levels,
                                      playerCount: playerCount)),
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
    final maxStars = Levels.world1.length * 3;
    final content = Column(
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
            PixelSticker(
                source: PixelStickers.pin,
                size: Size(compact ? 42 : 58, compact ? 56 : 75)),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'The first neighborhood is hungry. Build your streak one perfect order at a time.',
          style: TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 11,
            height: 1.45,
          ),
        ),
        SizedBox(height: compact ? 16 : 28),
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
            color: KitchenPalette.butter),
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
        const SizedBox(height: 9),
        Row(
          children: [
            const PixelSticker(source: PixelStickers.star, size: Size(48, 48)),
            const SizedBox(width: 8),
            Text(
              '$earned stars earned',
              style: const TextStyle(
                color: KitchenPalette.cream,
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          compact ? 'Choose a shift below' : 'Select a shift to clock in',
          style: const TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );

    return PixelPanel(
      color: KitchenPalette.inkSoft,
      borderColor: KitchenPalette.ember.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(18),
      child: content,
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

class _LevelGrid extends StatelessWidget {
  const _LevelGrid({
    required this.levels,
    required this.playerCount,
    this.shrinkWrap = false,
    this.physics,
  });

  final List<LevelDef> levels;
  final int playerCount;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.only(right: 4, bottom: 8),
      shrinkWrap: shrinkWrap,
      physics: physics,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 230,
        mainAxisExtent: 174,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
      ),
      itemCount: levels.length,
      itemBuilder: (context, index) => _LevelCard(
        level: levels[index],
        index: index,
        playerCount: playerCount,
      ),
    );
  }
}

class _LevelCard extends StatefulWidget {
  const _LevelCard(
      {required this.level, required this.index, required this.playerCount});

  final LevelDef level;
  final int index;
  final int playerCount;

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
                      Text(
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
                      const SizedBox(height: 8),
                      Text(
                        '${widget.level.duration.ceil()} SEC  /  ${widget.level.tileset.toUpperCase()}',
                        style: const TextStyle(
                          color: KitchenPalette.smoke,
                          fontFamily: 'monospace',
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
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
