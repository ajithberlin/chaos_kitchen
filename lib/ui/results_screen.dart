import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/registry/content_database.dart';
import 'components/pixel_icons.dart';
import 'components/pixel_nine_slice_button.dart';
import 'game_screen.dart';
import 'generated/shift_buttons.g.dart';

/// Post-level results screen matching the pixel-art cozy kitchen aesthetic.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.result,
    required this.playerCount,
  });

  final GameResult result;
  final int playerCount;

  @override
  Widget build(BuildContext context) {
    final level = result.level;
    final thresholds = level.starThresholds;
    final levels = ContentDatabase.instance?.levels.all ?? [level];
    final nextIndex = levels.indexWhere((l) => l.id == level.id) + 1;
    final hasNext = nextIndex > 0 && nextIndex < levels.length;
    final isSuccess = result.stars > 0;

    return Scaffold(
      backgroundColor: const Color(0xFF12101E),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Ambient Cozy Kitchen Background
          Image.asset(
            'assets/images/hero/shift_complete_bg.png',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.none,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFF161527),
            ),
          ),

          // 2. Dark Atmospheric Scrim for foreground contrast
          Container(
            color: const Color(0x9E0E0C1A),
          ),

          // 3. Screen Content
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 14,
                        ),
                        child: Column(
                          children: [
                            // Top Bar: Chaos Kitchen left, World 1 right
                            _buildTopBar(),

                            const Spacer(),

                            // Center Content: Banner, Level, Stars, Score, Buttons
                            _buildCenterContent(
                              context,
                              level: level,
                              thresholds: thresholds,
                              hasNext: hasNext,
                              nextLevel: hasNext ? levels[nextIndex] : null,
                              isSuccess: isSuccess,
                            ),

                            const Spacer(),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Brand & Subtitle
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0x2EFFFFFF),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: const Color(0x4DFFFFFF),
                  width: 1.2,
                ),
              ),
              child: const Center(
                child: PixelChefHatIcon(
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'CHAOS KITCHEN',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'monospace',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  'COOK • SERVE • TOGETHER',
                  style: TextStyle(
                    color: Color(0xFF9E9AB8),
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ],
        ),

        const Spacer(),

        // World tag
        const Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'WORLD 1',
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            SizedBox(height: 1),
            Text(
              'KITCHEN DISTRICT',
              style: TextStyle(
                color: Color(0xFF9E9AB8),
                fontFamily: 'monospace',
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCenterContent(
    BuildContext context, {
    required dynamic level,
    required List<int> thresholds,
    required bool hasNext,
    required dynamic nextLevel,
    required bool isSuccess,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Hero Wooden Banner with Cat Chef Mascot
        _buildHeroBanner(isSuccess),

        const SizedBox(height: 6),

        // 2. Level Designation Subtitle
        Text(
          '${level.id} ${level.name}',
          style: const TextStyle(
            color: Color(0xFFE2E8F0),
            fontFamily: 'monospace',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            shadows: [
              Shadow(
                color: Colors.black87,
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 3. Glowing Golden Star Rating Display
        _ResultsStarRow(starsEarned: result.stars),

        const SizedBox(height: 14),

        // 4. Score Capsule Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xE61A1D30),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFF383F5E),
              width: 1.5,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Score: ',
                style: TextStyle(
                  color: Colors.white,
                  fontFamily: 'monospace',
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                '${result.score}',
                style: const TextStyle(
                  color: Color(0xFFF9C74F),
                  fontFamily: 'monospace',
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 6),

        // 5. Star Threshold Guide
        if (thresholds.length >= 3)
          Text(
            'Stars at ${thresholds[0]} / ${thresholds[1]} / ${thresholds[2]} pts',
            style: const TextStyle(
              color: Color(0xFF8E8BA7),
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),

        const SizedBox(height: 22),

        // 6. Action Buttons with 9-Slice Slicing
        _buildButtonsRow(
          context,
          level: level,
          hasNext: hasNext,
          nextLevel: nextLevel,
          isSuccess: isSuccess,
        ),
      ],
    );
  }

  Widget _buildHeroBanner(bool isSuccess) {
    if (isSuccess) {
      return Image.asset(
        'assets/images/ui/generated/shift_complete_banner.png',
        width: 380,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
      );
    }

    // Failed shift fallback: Wooden banner with SHIFT OVER
    return Container(
      width: 320,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF4A3428),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF281C15), width: 3),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: const Center(
        child: Text(
          'SHIFT OVER',
          style: TextStyle(
            color: Color(0xFFF9C74F),
            fontFamily: 'monospace',
            fontSize: 26,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _buildButtonsRow(
    BuildContext context, {
    required dynamic level,
    required bool hasNext,
    required dynamic nextLevel,
    required bool isSuccess,
  }) {
    final showNext = isSuccess && hasNext && nextLevel != null;

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        // RETRY (Cream Secondary 9-Slice)
        PixelNineSliceButton(
          label: 'RETRY',
          states: ShiftButtons.byComponentAndState['btn_secondary']!,
          width: 130,
          height: 44,
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => GameScreen(
                  level: level,
                  playerCount: playerCount,
                ),
              ),
            );
          },
        ),

        // NEXT LEVEL (Golden Primary 9-Slice with Focus Brackets)
        if (showNext)
          PixelNineSliceButton(
            label: 'NEXT LEVEL',
            states: ShiftButtons.byComponentAndState['btn_primary']!,
            width: 164,
            height: 44,
            showFocusCorners: true,
            leadingIcon: const Icon(
              Icons.play_arrow_rounded,
              color: Color(0xFF1E1724),
              size: 20,
            ),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => GameScreen(
                    level: nextLevel,
                    playerCount: playerCount,
                  ),
                ),
              );
            },
          ),

        // LEVEL SELECT (Cream Secondary 9-Slice)
        PixelNineSliceButton(
          label: 'LEVEL SELECT',
          states: ShiftButtons.byComponentAndState['btn_secondary']!,
          width: 140,
          height: 44,
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}

/// 3 Glowing Pixel Stars with dynamic sparkle crosses
class _ResultsStarRow extends StatelessWidget {
  const _ResultsStarRow({required this.starsEarned});

  final int starsEarned;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SparklesPainter(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildStar(index: 0, earned: starsEarned >= 1),
            const SizedBox(width: 18),
            _buildStar(index: 1, earned: starsEarned >= 2, isCenter: true),
            const SizedBox(width: 18),
            _buildStar(index: 2, earned: starsEarned >= 3),
          ],
        ),
      ),
    );
  }

  Widget _buildStar({
    required int index,
    required bool earned,
    bool isCenter = false,
  }) {
    final size = isCenter ? 54.0 : 48.0;

    if (earned) {
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x66FFB703),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
        child: CustomPaint(
          size: Size(size, size),
          painter: const _PixelStarPainter(
            fillColor: Color(0xFFF9C74F),
            coreColor: Color(0xFFFFF0A6),
            borderColor: Color(0xFF1E1428),
          ),
        ),
      );
    }

    // Unearned dimmed star
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: const _PixelStarPainter(
          fillColor: Color(0xFF201E2E),
          coreColor: Color(0xFF2C283F),
          borderColor: Color(0xFF14121E),
        ),
      ),
    );
  }
}

/// Draws a 5-pointed pixel star with crisp outlines and 3D inner facets
class _PixelStarPainter extends CustomPainter {
  const _PixelStarPainter({
    required this.fillColor,
    required this.coreColor,
    required this.borderColor,
  });

  final Color fillColor;
  final Color coreColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2;
    final innerRadius = outerRadius * 0.42;

    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? outerRadius : innerRadius;
      final angle = (i * math.pi / 5) - (math.pi / 2);
      final x = center.dx + radius * math.cos(angle);
      final y = center.dy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    // Fill
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    // Inner highlight core
    final corePath = Path();
    final coreOuter = outerRadius * 0.65;
    final coreInner = innerRadius * 0.65;
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? coreOuter : coreInner;
      final angle = (i * math.pi / 5) - (math.pi / 2);
      final x = center.dx + radius * math.cos(angle);
      final y = center.dy + radius * math.sin(angle);
      if (i == 0) {
        corePath.moveTo(x, y);
      } else {
        corePath.lineTo(x, y);
      }
    }
    corePath.close();

    final corePaint = Paint()
      ..color = coreColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(corePath, corePaint);

    // Crisp outline
    final borderPaint = Paint()
      ..color = borderColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _PixelStarPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.coreColor != coreColor ||
      oldDelegate.borderColor != borderColor;
}

/// Draws decorative pixel sparkle crosses `+` around the stars
class _SparklesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFF9C74F)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.square;

    void drawCross(double x, double y, double arm) {
      canvas.drawLine(Offset(x - arm, y), Offset(x + arm, y), paint);
      canvas.drawLine(Offset(x, y - arm), Offset(x, y + arm), paint);
    }

    // Sparkle positions relative to star row
    drawCross(10, 14, 3.5);
    drawCross(22, size.height - 12, 2.5);
    drawCross(size.width * 0.36, 6, 2.0);
    drawCross(size.width * 0.64, size.height - 8, 2.0);
    drawCross(size.width - 24, 8, 3.5);
    drawCross(size.width - 12, size.height - 14, 2.5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
