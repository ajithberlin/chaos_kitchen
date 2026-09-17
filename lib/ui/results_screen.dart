import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/registry/content_database.dart';
import 'components/pixel_nine_slice_button.dart';
import 'game_screen.dart';
import '../game/systems/match_balance.dart';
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
    final thresholds = result.config?.dishTargets ?? level.starThresholds;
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

          // 3. Non-scrollable Screen Content (Fitted to screen)
          SafeArea(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: _buildContent(
                    context,
                    level: level,
                    thresholds: thresholds,
                    hasNext: hasNext,
                    nextLevel: hasNext ? levels[nextIndex] : null,
                    isSuccess: isSuccess,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required dynamic level,
    required List<int> thresholds,
    required bool hasNext,
    required dynamic nextLevel,
    required bool isSuccess,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // 1. Hero Wooden Banner with Cat Chef Mascot placed high at the top
        _buildHeroBanner(isSuccess),

        const SizedBox(height: 4),

        // 2. Level Designation Subtitle
        Text(
          '${level.id} ${level.name}',
          style: const TextStyle(
            color: Color(0xFFE2E8F0),
            fontFamily: 'monospace',
            fontSize: 13.5,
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

        const SizedBox(height: 8),

        if (result.config != null) ...[
          Text(
              '${result.practice ? 'PRACTICE · ' : ''}${result.config!.difficulty.label} · '
              '${result.completedDishes} dishes served · ${result.missedOrders} missed',
              style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 12)),
          const SizedBox(height: 6),
        ],
        // 3. Glowing Golden Star Rating Display
        _ResultsStarRow(starsEarned: result.stars),

        const SizedBox(height: 8),

        // 4. Score Capsule Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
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
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                '${result.score}',
                style: const TextStyle(
                  color: Color(0xFFF9C74F),
                  fontFamily: 'monospace',
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 4),

        // 5. Star Threshold Guide
        if (thresholds.length >= 3)
          Text(
            'Stars at ${thresholds[0]} / ${thresholds[1]} / ${thresholds[2]} ${result.config == null ? 'pts' : 'dishes'}',
            style: const TextStyle(
              color: Color(0xFF8E8BA7),
              fontFamily: 'monospace',
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),

        const SizedBox(height: 14),

        // 6. Action Buttons aligned on ONE horizontal line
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
        width: 320,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
      );
    }

    // Failed shift fallback: Wooden banner with SHIFT OVER
    return Container(
      width: 290,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
            fontSize: 24,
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
    final networked = result.mode == 'lanCoop';
    final showNext = isSuccess &&
        hasNext &&
        nextLevel != null &&
        !networked &&
        !result.practice;

    // Aligned on ONE horizontal line side by side
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // RETRY (Cream Secondary 9-Slice)
        PixelNineSliceButton(
          label: networked ? 'LOBBY' : 'RETRY',
          states: ShiftButtons.byComponentAndState['btn_secondary']!,
          width: 120,
          height: 40,
          fontSize: 12.5,
          onPressed: () {
            if (networked) {
              Navigator.of(context).pop();
              return;
            }
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => GameScreen(
                  level: level,
                  playerCount: playerCount,
                  difficulty:
                      result.config?.difficulty ?? GameDifficulty.normal,
                ),
              ),
            );
          },
        ),

        // NEXT LEVEL (Golden Primary 9-Slice with Focus Brackets)
        if (showNext) ...[
          const SizedBox(width: 14),
          PixelNineSliceButton(
            label: 'NEXT LEVEL',
            states: ShiftButtons.byComponentAndState['btn_primary']!,
            width: 154,
            height: 40,
            fontSize: 12.5,
            showFocusCorners: true,
            leadingIcon: const Icon(
              Icons.play_arrow_rounded,
              color: Color(0xFF1E1724),
              size: 18,
            ),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => GameScreen(
                    level: nextLevel,
                    playerCount: playerCount,
                    difficulty:
                        result.config?.difficulty ?? GameDifficulty.normal,
                  ),
                ),
              );
            },
          ),
        ],

        const SizedBox(width: 14),

        // LEVEL SELECT (Cream Secondary 9-Slice)
        PixelNineSliceButton(
          label: networked ? 'BACK' : 'LEVEL SELECT',
          states: ShiftButtons.byComponentAndState['btn_secondary']!,
          width: 134,
          height: 40,
          fontSize: 12.5,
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
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildStar(index: 0, earned: starsEarned >= 1),
            const SizedBox(width: 16),
            _buildStar(index: 1, earned: starsEarned >= 2, isCenter: true),
            const SizedBox(width: 16),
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
    final size = isCenter ? 46.0 : 40.0;

    if (earned) {
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x66FFB703),
              blurRadius: 14,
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
      ..strokeWidth = 2.2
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
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.square;

    void drawCross(double x, double y, double arm) {
      canvas.drawLine(Offset(x - arm, y), Offset(x + arm, y), paint);
      canvas.drawLine(Offset(x, y - arm), Offset(x, y + arm), paint);
    }

    // Sparkle positions relative to star row
    drawCross(10, 12, 3.0);
    drawCross(20, size.height - 10, 2.2);
    drawCross(size.width * 0.36, 5, 1.8);
    drawCross(size.width * 0.64, size.height - 6, 1.8);
    drawCross(size.width - 20, 6, 3.0);
    drawCross(size.width - 10, size.height - 12, 2.2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
