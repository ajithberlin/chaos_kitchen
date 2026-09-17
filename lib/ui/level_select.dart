import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../game/level/level_def.dart';
import '../game/registry/content_database.dart';
import 'components/game_top_bar.dart';
import 'game_screen.dart';
import 'match_setup_dialog.dart';
import '../game/systems/progression_service.dart';
import 'pixel_ui.dart';

String levelArtAsset(LevelDef level) {
  if (level.worldId != '1') {
    return 'assets/images/ui/generated/levels/${level.tileset}_preview.png';
  }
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

/// Legacy in-memory records retained for callers migrating from score stars.
/// New gameplay and UI use ProgressionService.
class Progress {
  static final Map<String, int> stars = {};
  static int unlocked = 1;

  static void record(LevelDef level, int starCount, List<LevelDef> all) {
    if (starCount < 1) return;
    final prev = stars[level.id] ?? 0;
    if (starCount > prev) stars[level.id] = starCount;
    // Destination worlds are open for exploration; their results must not
    // advance the original district's sequential unlock counter.
    if (level.worldId != '1') return;
    final idx = all.indexWhere((l) => l.id == level.id);
    if (idx >= 0 && idx + 2 > unlocked) {
      unlocked = (idx + 2).clamp(1, all.length);
    }
  }
}

/// World 1 progression board for local solo or couch co-op.
///
/// Designed to match the 16-bit retro service board mockup:
/// - TopBar: GameTopBar with World 1 title, profile pill, and settings button.
/// - Banner: Panoramic Kitchen District illustration with cream parchment stats,
///   action tags (COOK, SERVE, EXPLORE), and BEST RUN gold pill.
/// - Rail: Horizontal scrolling shifts with parchment active cards, pixel corner brackets,
///   cat chef mascot, and themed silhouettes for locked shifts.
/// - Ground: Cobblestone trim with sitting calico kitten and chalkboard sign.
class LevelSelectScreen extends StatefulWidget {
  const LevelSelectScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen> {
  String _worldId = '1';
  @override
  void initState() {
    super.initState();
    ProgressionService.instance.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ProgressionService.instance.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allLevels =
        ContentDatabase.instance?.levels.all ?? const <LevelDef>[];
    final worlds = <String, LevelDef>{};
    for (final level in allLevels) {
      worlds.putIfAbsent(level.worldId, () => level);
    }
    final levels = allLevels.where((l) => l.worldId == _worldId).toList();
    final world = worlds[_worldId];
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxWidth < 900 || constraints.maxHeight < 520;
            final isShort = constraints.maxHeight < 460;

            final bannerHeight = isShort ? 116.0 : (compact ? 130.0 : 152.0);
            final railHeight = isShort ? 140.0 : (compact ? 152.0 : 166.0);
            final bottomTrimHeight = isShort ? 38.0 : (compact ? 46.0 : 54.0);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 14 : 28,
                    compact ? 8 : 14,
                    compact ? 14 : 28,
                    0,
                  ),
                  child: GameTopBar(
                    title: 'WORLD $_worldId',
                    subtitle: 'SERVICE BOARD',
                    compact: compact,
                    onBack: () => Navigator.of(context).pop(),
                  ),
                ),
                SizedBox(height: isShort ? 6 : (compact ? 8 : 12)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 28),
                  child: SizedBox(
                    height: bannerHeight,
                    child: _WorldSummaryBanner(compact: compact, world: world),
                  ),
                ),
                SizedBox(height: isShort ? 5 : (compact ? 8 : 10)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 28),
                  child: Row(children: [
                    Expanded(
                        child: _ShiftHeader(
                            compact: compact,
                            showHint: constraints.maxWidth >= 600)),
                    const SizedBox(width: 12),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const ValueKey('world-selector'),
                        value: _worldId,
                        isDense: true,
                        dropdownColor: KitchenPalette.ink,
                        style: const TextStyle(
                            color: Color(0xFFFFF1D0), fontSize: 12),
                        items: [
                          for (final entry in worlds.entries)
                            DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value.worldName))
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _worldId = value);
                        },
                      ),
                    ),
                  ]),
                ),
                SizedBox(height: isShort ? 4 : 6),
                Expanded(
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: compact ? 14 : 28),
                    child: _LevelRail(
                      levels: levels,
                      playerCount: widget.playerCount,
                      compact: compact,
                      cardHeight: railHeight,
                    ),
                  ),
                ),
                _BottomGroundTrim(height: bottomTrimHeight),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Middle panoramic district banner with parchment card overlay and action pills.
class _WorldSummaryBanner extends StatelessWidget {
  const _WorldSummaryBanner({this.compact = false, this.world});

  final bool compact;
  final LevelDef? world;

  @override
  Widget build(BuildContext context) {
    final allLevels =
        ContentDatabase.instance?.levels.all ?? const <LevelDef>[];
    final worldLevels =
        allLevels.where((l) => l.worldId == (world?.worldId ?? '1'));
    final earned = worldLevels.fold<int>(
        0, (sum, l) => sum + ProgressionService.instance.bestStars(l.id));
    final maxStars = worldLevels.length * 3;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161426),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5B84C), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            offset: const Offset(0, 4),
            blurRadius: 6,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            // Full-width District Background Illustration
            Positioned.fill(
              child: Image.asset(
                world != null && world!.worldId != '1'
                    ? 'assets/images/ui/generated/levels/${world!.tileset}_preview.gif'
                    : 'assets/images/ui/generated/levels/world1_district_banner.png',
                fit: BoxFit.cover,
                alignment: const Alignment(0.2, -0.22),
                filterQuality: FilterQuality.none,
              ),
            ),

            // Left Parchment Paper Card with Torn Edge
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: compact ? 260 : 310,
              child: ClipPath(
                clipper: const _ParchmentClipper(),
                child: Container(
                  color: const Color(0xFFFFF4DC),
                  padding: EdgeInsets.fromLTRB(
                    compact ? 14 : 18,
                    compact ? 10 : 14,
                    compact ? 22 : 28,
                    compact ? 10 : 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        world?.worldName ?? 'Kitchen district',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFF1B1926),
                          fontFamily: 'monospace',
                          fontSize: compact ? 14 : 16.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(height: compact ? 2 : 4),
                      Text(
                        world != null && world!.worldId != '1'
                            ? '${world!.orderPool.length} signature recipes.\nCook, plate and serve together.'
                            : 'The neighborhood is hungry.\nBuild your streak one order at a time.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFF5C5771),
                          fontFamily: 'monospace',
                          fontSize: compact ? 8.5 : 9.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFEAA824),
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$earned / $maxStars',
                            style: TextStyle(
                              color: const Color(0xFF1B1926),
                              fontFamily: 'monospace',
                              fontSize: compact ? 10 : 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: compact ? 4 : 6),
                      // Sleek progress bar
                      Container(
                        height: compact ? 5 : 6,
                        decoration: BoxDecoration(
                          color: const Color(0xFF25233A),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: maxStars == 0
                              ? 0
                              : (earned / maxStars).clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF38B6FF),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Top-Right Action Badges: COOK, SERVE, EXPLORE
            Positioned(
              top: compact ? 8 : 10,
              right: compact ? 10 : 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _actionBadge('COOK'),
                  const SizedBox(height: 3),
                  _actionBadge('SERVE'),
                  const SizedBox(height: 3),
                  _actionBadge('EXPLORE'),
                ],
              ),
            ),

            // Bottom-Right BEST RUN Gold Pill
            Positioned(
              bottom: compact ? 8 : 10,
              right: compact ? 10 : 14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF151426),
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: const Color(0xFFF4C542), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      offset: const Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.military_tech_rounded,
                      color: Color(0xFFF4C542),
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'BEST RUN',
                          style: TextStyle(
                            color: Color(0xFFF4C542),
                            fontFamily: 'monospace',
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                        Text(
                          '$earned stars earned',
                          style: const TextStyle(
                            color: Color(0xFFFFF1D0),
                            fontFamily: 'monospace',
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: const Color(0xFF4E3220),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF8B5A36), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            offset: const Offset(0, 1.5),
            blurRadius: 2,
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFFFFF1D0),
          fontFamily: 'monospace',
          fontSize: 7.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Clipper producing a subtle scalloped torn parchment paper edge.
class _ParchmentClipper extends CustomClipper<Path> {
  const _ParchmentClipper();

  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(0, 0);
    path.lineTo(size.width - 10, 0);

    const scallops = 8;
    final step = size.height / scallops;
    for (int i = 0; i < scallops; i++) {
      final yMid = (i + 0.5) * step;
      final yEnd = (i + 1) * step;
      final xWave = (i % 2 == 0) ? size.width : (size.width - 9);
      path.quadraticBezierTo(xWave, yMid, size.width - 5, yEnd);
    }

    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Subheader row with "SHIFTS" and "DRAG TO EXPLORE >" indicator.
class _ShiftHeader extends StatelessWidget {
  const _ShiftHeader({this.compact = false, this.showHint = true});

  final bool compact;
  final bool showHint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text(
          'SHIFTS',
          style: TextStyle(
            color: Color(0xFFFFF1D0),
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.8,
          ),
        ),
        const Spacer(),
        if (showHint)
          Icon(
            Icons.map_outlined,
            color: const Color(0xFF7A7694),
            size: compact ? 13 : 15,
          ),
        if (showHint) const SizedBox(width: 5),
        if (showHint)
          Text(
            'DRAG TO EXPLORE >',
            style: TextStyle(
              color: const Color(0xFF7A7694),
              fontFamily: 'monospace',
              fontSize: compact ? 8 : 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
      ],
    );
  }
}

/// Horizontal scrolling level rail.
class _LevelRail extends StatelessWidget {
  const _LevelRail({
    required this.levels,
    required this.playerCount,
    required this.cardHeight,
    this.compact = false,
  });

  final List<LevelDef> levels;
  final int playerCount;
  final double cardHeight;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 4),
      itemCount: levels.length,
      separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (context, index) => SizedBox(
        width: compact ? 218 : 246,
        height: cardHeight,
        child: _LevelCard(
          level: levels[index],
          index: index,
          playerCount: playerCount,
          compact: compact,
        ),
      ),
    );
  }
}

/// Individual shift card supporting unlocked cream styling and locked slate styling.
class _LevelCard extends StatefulWidget {
  const _LevelCard({
    required this.level,
    required this.index,
    required this.playerCount,
    this.compact = false,
  });

  final LevelDef level;
  final int index;
  final int playerCount;
  final bool compact;

  @override
  State<_LevelCard> createState() => _LevelCardState();
}

class _LevelCardState extends State<_LevelCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final locked = !ProgressionService.instance.isUnlocked(widget.level.id);
    final starCount = ProgressionService.instance.bestStars(widget.level.id);

    return Semantics(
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
              : () async {
                  final difficulty = await showMatchSetup(
                      context, widget.level, widget.playerCount);
                  if (!context.mounted || difficulty == null) return;
                  await Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => GameScreen(
                          level: widget.level,
                          playerCount: widget.playerCount,
                          difficulty: difficulty)));
                  if (mounted) setState(() {});
                },
          child: Transform.translate(
            offset: Offset(0, _hovered && !locked ? -4 : 0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: EdgeInsets.fromLTRB(
                widget.compact ? 12 : 14,
                widget.compact ? 10 : 12,
                widget.compact ? 12 : 14,
                widget.compact ? 10 : 12,
              ),
              decoration: BoxDecoration(
                color:
                    locked ? const Color(0xFF1E1D31) : const Color(0xFFFFF5DE),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: locked
                      ? const Color(0xFF32304D)
                      : const Color(0xFFE5B84C),
                  width: locked ? 1.5 : 2.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: locked ? 0.35 : 0.5),
                    offset: Offset(0, _hovered && !locked ? 6 : 4),
                    blurRadius: _hovered && !locked ? 6 : 3,
                  ),
                  if (_hovered && !locked)
                    BoxShadow(
                      color: const Color(0xFFE5B84C).withValues(alpha: 0.25),
                      blurRadius: 12,
                    ),
                ],
              ),
              child: Stack(
                children: [
                  // Gold pixel corner brackets for unlocked active cards
                  if (!locked)
                    const Positioned.fill(
                      child: CustomPaint(
                        painter: _PixelCornerBracketPainter(
                          color: Color(0xFFD4A232),
                        ),
                      ),
                    ),

                  // Main content column
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge and Lock row
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: locked
                                  ? const Color(0xFF2B2943)
                                  : const Color(0xFF1C1A29),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              widget.level.id,
                              style: TextStyle(
                                color: locked
                                    ? const Color(0xFF8E8AA6)
                                    : Colors.white,
                                fontFamily: 'monospace',
                                fontSize: widget.compact ? 9.5 : 10.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (locked)
                            const Icon(
                              Icons.lock_rounded,
                              color: Color(0xFF8E8AA6),
                              size: 16,
                            )
                          else if (widget.level.isBoss)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: KitchenPalette.tomato,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: const Text(
                                'BOSS',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontFamily: 'monospace',
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                        ],
                      ),
                      SizedBox(height: widget.compact ? 5 : 7),

                      // Level title
                      Padding(
                        padding: const EdgeInsets.only(right: 68),
                        child: Text(
                          widget.level.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: locked
                                ? const Color(0xFF767290)
                                : const Color(0xFF1C1A27),
                            fontFamily: 'monospace',
                            fontSize: widget.compact ? 12 : 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),

                      // Duration / tileset subtitle
                      Padding(
                        padding: const EdgeInsets.only(right: 68),
                        child: Text(
                          '${widget.level.duration.ceil()} SEC / ${widget.level.tileset.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: locked
                                ? const Color(0xFF4F4C68)
                                : const Color(0xFF6B667C),
                            fontFamily: 'monospace',
                            fontSize: widget.compact ? 7.5 : 8.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),

                      // Stars row
                      Row(
                        children: [
                          for (int s = 0; s < 3; s++)
                            Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: Icon(
                                locked
                                    ? Icons.star_rounded
                                    : (s < starCount
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded),
                                color: locked
                                    ? const Color(0xFF2E2C48)
                                    : (s < starCount
                                        ? const Color(0xFFF4C542)
                                        : const Color(0xFFAFA798)),
                                size: widget.compact ? 15 : 17,
                              ),
                            ),
                          const SizedBox(width: 4),
                          if (!locked)
                            Text(
                              starCount == 0 ? '' : '$starCount/3',
                              style: const TextStyle(
                                color: Color(0xFF6B667C),
                                fontFamily: 'monospace',
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),

                  // Right side illustration: Mascot sticker for active, Silhouette for locked
                  Positioned(
                    right: 0,
                    bottom: widget.compact ? 2 : 6,
                    child: locked
                        ? _ShiftSilhouette(levelId: widget.level.id)
                        : _ShiftActiveMascot(
                            level: widget.level,
                            index: widget.index,
                            compact: widget.compact,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Active shift mascot sticker: cat chef badge with spatula for 1-1.
class _ShiftActiveMascot extends StatelessWidget {
  const _ShiftActiveMascot({
    required this.level,
    required this.index,
    this.compact = false,
  });

  final LevelDef level;
  final int index;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // 1-1 displays the cat chef badge holding spatula
    return ClipOval(
      child: Image.asset(
        level.worldId == '1'
            ? 'assets/images/ui/generated/cat_chef_badge.png'
            : levelArtAsset(level),
        key: index == 0 ? const ValueKey('level-select-sticker') : null,
        width: compact ? 52 : 62,
        height: compact ? 52 : 62,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.none,
      ),
    );
  }
}

/// Themed pixel silhouettes for locked cards (pot, pan, burger, dishes, cafe, inferno).
class _ShiftSilhouette extends StatelessWidget {
  const _ShiftSilhouette({required this.levelId});

  final String levelId;

  @override
  Widget build(BuildContext context) {
    const size = 52.0;
    const color = Color(0xFF28263F);
    const highlight = Color(0xFF343252);

    switch (levelId) {
      case '1-2':
        return const CustomPaint(
          size: Size(size, size),
          painter: _PixelPotSilhouettePainter(
            color: color,
            highlightColor: highlight,
          ),
        );
      case '1-3':
        return const CustomPaint(
          size: Size(size, size),
          painter: _PixelPanSilhouettePainter(
            color: color,
            highlightColor: highlight,
          ),
        );
      case '1-4':
        return const CustomPaint(
          size: Size(size, size),
          painter: _PixelBurgerSilhouettePainter(
            color: color,
            highlightColor: highlight,
          ),
        );
      case '1-5':
        return const CustomPaint(
          size: Size(size, size),
          painter: _PixelDishesSilhouettePainter(
            color: color,
            highlightColor: highlight,
          ),
        );
      case '1-6':
        return const CustomPaint(
          size: Size(size, size),
          painter: _PixelCafeSilhouettePainter(
            color: color,
            highlightColor: highlight,
          ),
        );
      case '1-Boss':
        return const CustomPaint(
          size: Size(size, size),
          painter: _PixelInfernoSilhouettePainter(
            color: Color(0xFF3A2533),
            highlightColor: Color(0xFF4E2C3D),
          ),
        );
      default:
        return const CustomPaint(
          size: Size(size, size),
          painter: _PixelPotSilhouettePainter(
            color: color,
            highlightColor: highlight,
          ),
        );
    }
  }
}

/// Pixel corner brackets painter for active retro parchment cards.
class _PixelCornerBracketPainter extends CustomPainter {
  const _PixelCornerBracketPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    const cornerSize = 7.0;
    const thickness = 2.0;

    // Top-Left
    canvas.drawRect(const Rect.fromLTWH(0, 0, cornerSize, thickness), paint);
    canvas.drawRect(const Rect.fromLTWH(0, 0, thickness, cornerSize), paint);

    // Top-Right
    canvas.drawRect(
      Rect.fromLTWH(size.width - cornerSize, 0, cornerSize, thickness),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width - thickness, 0, thickness, cornerSize),
      paint,
    );

    // Bottom-Left
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - thickness, cornerSize, thickness),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - cornerSize, thickness, cornerSize),
      paint,
    );

    // Bottom-Right
    canvas.drawRect(
      Rect.fromLTWH(
        size.width - cornerSize,
        size.height - thickness,
        cornerSize,
        thickness,
      ),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width - thickness,
        size.height - cornerSize,
        thickness,
        cornerSize,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _PixelCornerBracketPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Cooking pot silhouette painter with steam for Card 1-2.
class _PixelPotSilhouettePainter extends CustomPainter {
  const _PixelPotSilhouettePainter({
    required this.color,
    required this.highlightColor,
  });

  final Color color;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final basePaint = Paint()..color = color;
    final hlPaint = Paint()..color = highlightColor;

    // Pot Body
    final potBody = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.18, h * 0.42, w * 0.64, h * 0.46),
      const Radius.circular(5),
    );
    canvas.drawRRect(potBody, basePaint);

    // Pot Rim
    final potRim = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.38, w * 0.72, h * 0.08),
      const Radius.circular(2),
    );
    canvas.drawRRect(potRim, hlPaint);

    // Side Handles
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.06, h * 0.44, w * 0.08, h * 0.16),
        const Radius.circular(2),
      ),
      hlPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.86, h * 0.44, w * 0.08, h * 0.16),
        const Radius.circular(2),
      ),
      hlPaint,
    );

    // Steam wisps
    final steamPaint = Paint()
      ..color = highlightColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final p1 = Path()
      ..moveTo(w * 0.36, h * 0.32)
      ..quadraticBezierTo(w * 0.32, h * 0.22, w * 0.38, h * 0.14);
    final p2 = Path()
      ..moveTo(w * 0.50, h * 0.30)
      ..quadraticBezierTo(w * 0.54, h * 0.20, w * 0.48, h * 0.10);
    final p3 = Path()
      ..moveTo(w * 0.64, h * 0.32)
      ..quadraticBezierTo(w * 0.68, h * 0.22, w * 0.62, h * 0.14);

    canvas.drawPath(p1, steamPaint);
    canvas.drawPath(p2, steamPaint);
    canvas.drawPath(p3, steamPaint);
  }

  @override
  bool shouldRepaint(covariant _PixelPotSilhouettePainter oldDelegate) => false;
}

/// Frying pan with flames silhouette painter for Card 1-3.
class _PixelPanSilhouettePainter extends CustomPainter {
  const _PixelPanSilhouettePainter({
    required this.color,
    required this.highlightColor,
  });

  final Color color;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final basePaint = Paint()..color = color;
    final hlPaint = Paint()..color = highlightColor;

    // Pan bowl
    final panRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.10, h * 0.52, w * 0.56, h * 0.26),
      bottomLeft: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
    );
    canvas.drawRRect(panRect, basePaint);

    // Pan handle extending up and right
    final handlePaint = Paint()
      ..color = hlPaint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(w * 0.64, h * 0.58),
      Offset(w * 0.94, h * 0.44),
      handlePaint,
    );

    // Sizzling flame / steam tongue
    final flamePath = Path()
      ..moveTo(w * 0.24, h * 0.48)
      ..quadraticBezierTo(w * 0.20, h * 0.30, w * 0.30, h * 0.22)
      ..quadraticBezierTo(w * 0.34, h * 0.36, w * 0.38, h * 0.48)
      ..moveTo(w * 0.40, h * 0.48)
      ..quadraticBezierTo(w * 0.44, h * 0.26, w * 0.50, h * 0.20)
      ..quadraticBezierTo(w * 0.54, h * 0.34, w * 0.56, h * 0.48);

    final flamePaint = Paint()
      ..color = highlightColor.withValues(alpha: 0.75)
      ..style = PaintingStyle.fill;

    canvas.drawPath(flamePath, flamePaint);
  }

  @override
  bool shouldRepaint(covariant _PixelPanSilhouettePainter oldDelegate) => false;
}

/// Stacked Burger silhouette painter for Card 1-4.
class _PixelBurgerSilhouettePainter extends CustomPainter {
  const _PixelBurgerSilhouettePainter({
    required this.color,
    required this.highlightColor,
  });

  final Color color;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final basePaint = Paint()..color = color;
    final hlPaint = Paint()..color = highlightColor;

    // Top Bun Dome
    final bunRect = Rect.fromLTWH(w * 0.16, h * 0.22, w * 0.68, h * 0.32);
    canvas.drawArc(bunRect, math.pi, math.pi, true, basePaint);

    // Lettuce ruffle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.40, w * 0.76, h * 0.08),
        const Radius.circular(2),
      ),
      hlPaint,
    );

    // Patty 1
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.16, h * 0.50, w * 0.68, h * 0.10),
        const Radius.circular(3),
      ),
      basePaint,
    );

    // Cheese slice notch
    final cheesePath = Path()
      ..moveTo(w * 0.18, h * 0.62)
      ..lineTo(w * 0.82, h * 0.62)
      ..lineTo(w * 0.74, h * 0.70)
      ..lineTo(w * 0.50, h * 0.64)
      ..lineTo(w * 0.34, h * 0.72)
      ..close();
    canvas.drawPath(cheesePath, hlPaint);

    // Bottom Bun
    final btmBun = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.16, h * 0.72, w * 0.68, h * 0.12),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawRRect(btmBun, basePaint);
  }

  @override
  bool shouldRepaint(covariant _PixelBurgerSilhouettePainter oldDelegate) =>
      false;
}

/// Dishes stack silhouette painter for Card 1-5.
class _PixelDishesSilhouettePainter extends CustomPainter {
  const _PixelDishesSilhouettePainter({
    required this.color,
    required this.highlightColor,
  });

  final Color color;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final basePaint = Paint()..color = color;
    final hlPaint = Paint()..color = highlightColor;

    // 3 Stacked Plates
    for (int i = 0; i < 3; i++) {
      final y = h * (0.54 + i * 0.10);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.50, y),
          width: w * 0.72,
          height: h * 0.14,
        ),
        basePaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.50, y - 2),
          width: w * 0.68,
          height: h * 0.10,
        ),
        hlPaint,
      );
    }

    // Soap bubbles
    canvas.drawCircle(Offset(w * 0.36, h * 0.34), w * 0.08, hlPaint);
    canvas.drawCircle(Offset(w * 0.60, h * 0.28), w * 0.06, hlPaint);
    canvas.drawCircle(Offset(w * 0.50, h * 0.40), w * 0.05, hlPaint);
  }

  @override
  bool shouldRepaint(covariant _PixelDishesSilhouettePainter oldDelegate) =>
      false;
}

/// Cafe cup silhouette painter for Card 1-6.
class _PixelCafeSilhouettePainter extends CustomPainter {
  const _PixelCafeSilhouettePainter({
    required this.color,
    required this.highlightColor,
  });

  final Color color;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final basePaint = Paint()..color = color;
    final hlPaint = Paint()..color = highlightColor;

    // Cup body
    final cup = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.20, h * 0.42, w * 0.52, h * 0.36),
      bottomLeft: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
    );
    canvas.drawRRect(cup, basePaint);

    // Cup rim
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.46, h * 0.42),
        width: w * 0.52,
        height: h * 0.12,
      ),
      hlPaint,
    );

    // Handle
    final handlePaint = Paint()
      ..color = hlPaint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawArc(
      Rect.fromLTWH(w * 0.62, h * 0.48, w * 0.24, h * 0.22),
      -math.pi / 2,
      math.pi,
      false,
      handlePaint,
    );

    // Rising aroma steam
    final steamPaint = Paint()
      ..color = highlightColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final steam = Path()
      ..moveTo(w * 0.46, h * 0.34)
      ..quadraticBezierTo(w * 0.40, h * 0.24, w * 0.48, h * 0.14);
    canvas.drawPath(steam, steamPaint);
  }

  @override
  bool shouldRepaint(covariant _PixelCafeSilhouettePainter oldDelegate) =>
      false;
}

/// Boss Inferno cauldron / flame skull silhouette for 1-Boss.
class _PixelInfernoSilhouettePainter extends CustomPainter {
  const _PixelInfernoSilhouettePainter({
    required this.color,
    required this.highlightColor,
  });

  final Color color;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final basePaint = Paint()..color = color;
    final hlPaint = Paint()..color = highlightColor;

    // Heavy cauldron bowl
    final bowl = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.14, h * 0.44, w * 0.72, h * 0.40),
      bottomLeft: const Radius.circular(12),
      bottomRight: const Radius.circular(12),
    );
    canvas.drawRRect(bowl, basePaint);

    // Cauldron lip
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.10, h * 0.40, w * 0.80, h * 0.10),
        const Radius.circular(3),
      ),
      hlPaint,
    );

    // Flame burst tongues rising
    final flames = Path()
      ..moveTo(w * 0.24, h * 0.38)
      ..quadraticBezierTo(w * 0.20, h * 0.18, w * 0.32, h * 0.10)
      ..quadraticBezierTo(w * 0.38, h * 0.24, w * 0.44, h * 0.38)
      ..moveTo(w * 0.46, h * 0.38)
      ..quadraticBezierTo(w * 0.50, h * 0.12, w * 0.60, h * 0.08)
      ..quadraticBezierTo(w * 0.64, h * 0.22, w * 0.72, h * 0.38);

    canvas.drawPath(flames, hlPaint);
  }

  @override
  bool shouldRepaint(covariant _PixelInfernoSilhouettePainter oldDelegate) =>
      false;
}

/// Bottom cobblestone street trim with the sitting calico kitten on the left
/// and the chalkboard sign on the right, matching the reference mockup.
class _BottomGroundTrim extends StatelessWidget {
  const _BottomGroundTrim({this.height = 54});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background district banner aligned to the bottom cobblestones, kitten & blackboard
          Image.asset(
            'assets/images/ui/generated/levels/world1_district_banner.png',
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            filterQuality: FilterQuality.none,
          ),
          // Subtle top gradient shadow to blend into the dark navy screen
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    KitchenPalette.ink,
                    KitchenPalette.ink.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
