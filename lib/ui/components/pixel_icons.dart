import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Crisp, pixel-art style Chef Hat icon.
class PixelChefHatIcon extends StatelessWidget {
  const PixelChefHatIcon({
    super.key,
    this.size = 28,
    this.color = Colors.white,
    this.outlineColor = const Color(0xFF1E1B2E),
  });

  final double size;
  final Color color;
  final Color outlineColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _ChefHatPainter(
        color: color,
        outlineColor: outlineColor,
      ),
    );
  }
}

class _ChefHatPainter extends CustomPainter {
  const _ChefHatPainter({required this.color, required this.outlineColor});

  final Color color;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final shadowPaint = Paint()
      ..color = const Color(0xFFD6DBE6)
      ..style = PaintingStyle.fill;

    final outlinePaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.07)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final hatPath = Path();
    // Hat puff lobes
    hatPath.moveTo(w * 0.20, h * 0.65);
    // Left puff
    hatPath.cubicTo(w * 0.05, h * 0.50, w * 0.05, h * 0.26, w * 0.26, h * 0.22);
    // Center-left puff
    hatPath.cubicTo(w * 0.28, h * 0.08, w * 0.44, h * 0.05, w * 0.50, h * 0.06);
    // Center-right puff
    hatPath.cubicTo(w * 0.56, h * 0.05, w * 0.72, h * 0.08, w * 0.74, h * 0.22);
    // Right puff
    hatPath.cubicTo(w * 0.95, h * 0.26, w * 0.95, h * 0.50, w * 0.80, h * 0.65);
    hatPath.close();

    // Brim / headband
    final brimRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.22, h * 0.65, w * 0.56, h * 0.26),
      Radius.circular(w * 0.06),
    );

    // Draw shadow on lower hat puffs
    canvas.drawPath(hatPath, shadowPaint);
    canvas.drawPath(
      Path()
        ..addOval(Rect.fromCircle(center: Offset(w * 0.5, h * 0.32), radius: w * 0.30))
        ..addOval(Rect.fromCircle(center: Offset(w * 0.3, h * 0.40), radius: w * 0.22))
        ..addOval(Rect.fromCircle(center: Offset(w * 0.7, h * 0.40), radius: w * 0.22)),
      fillPaint,
    );

    // Outline hat puff
    canvas.drawPath(hatPath, outlinePaint);

    // Draw brim
    canvas.drawRRect(brimRect, fillPaint);
    canvas.drawRRect(brimRect, outlinePaint);

    // Inner pleats/lines on brim
    final pleatPaint = Paint()
      ..color = outlineColor.withValues(alpha: 0.35)
      ..strokeWidth = math.max(1.0, w * 0.05)
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(w * 0.40, h * 0.70), Offset(w * 0.40, h * 0.86), pleatPaint);
    canvas.drawLine(Offset(w * 0.50, h * 0.70), Offset(w * 0.50, h * 0.86), pleatPaint);
    canvas.drawLine(Offset(w * 0.60, h * 0.70), Offset(w * 0.60, h * 0.86), pleatPaint);
  }

  @override
  bool shouldRepaint(_ChefHatPainter oldDelegate) =>
      color != oldDelegate.color || outlineColor != oldDelegate.outlineColor;
}

/// Crisp, pixel-art style Multiplayer / Co-op icon.
class PixelMultiplayerIcon extends StatelessWidget {
  const PixelMultiplayerIcon({
    super.key,
    this.size = 28,
    this.color = Colors.white,
    this.outlineColor = const Color(0xFF1E1B2E),
  });

  final double size;
  final Color color;
  final Color outlineColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _MultiplayerPainter(
        color: color,
        outlineColor: outlineColor,
      ),
    );
  }
}

class _MultiplayerPainter extends CustomPainter {
  const _MultiplayerPainter({required this.color, required this.outlineColor});

  final Color color;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final outline = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.07)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // Left person silhouette
    final p1Head = Rect.fromCircle(center: Offset(w * 0.34, h * 0.36), radius: w * 0.16);
    final p1Body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.58, w * 0.40, h * 0.34),
      Radius.circular(w * 0.12),
    );

    // Right person silhouette
    final p2Head = Rect.fromCircle(center: Offset(w * 0.68, h * 0.38), radius: w * 0.14);
    final p2Body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.50, h * 0.60, w * 0.36, h * 0.32),
      Radius.circular(w * 0.10),
    );

    // Draw p2 (behind)
    canvas.drawOval(p2Head, fill);
    canvas.drawOval(p2Head, outline);
    canvas.drawRRect(p2Body, fill);
    canvas.drawRRect(p2Body, outline);

    // Draw p1 (front)
    canvas.drawOval(p1Head, fill);
    canvas.drawOval(p1Head, outline);
    canvas.drawRRect(p1Body, fill);
    canvas.drawRRect(p1Body, outline);
  }

  @override
  bool shouldRepaint(_MultiplayerPainter oldDelegate) =>
      color != oldDelegate.color || outlineColor != oldDelegate.outlineColor;
}

/// Crisp, pixel-art style Home / Room icon for Host Game.
class PixelHomeIcon extends StatelessWidget {
  const PixelHomeIcon({
    super.key,
    this.size = 28,
    this.color = const Color(0xFFC7F9CC),
    this.outlineColor = const Color(0xFF16382B),
  });

  final double size;
  final Color color;
  final Color outlineColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _HomePainter(color: color, outlineColor: outlineColor),
    );
  }
}

class _HomePainter extends CustomPainter {
  const _HomePainter({required this.color, required this.outlineColor});

  final Color color;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()..color = color;
    final outline = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, w * 0.08)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final roof = Path()
      ..moveTo(w * 0.50, h * 0.14)
      ..lineTo(w * 0.88, h * 0.46)
      ..lineTo(w * 0.80, h * 0.48)
      ..lineTo(w * 0.50, h * 0.24)
      ..lineTo(w * 0.20, h * 0.48)
      ..lineTo(w * 0.12, h * 0.46)
      ..close();

    final body = Path()
      ..moveTo(w * 0.22, h * 0.44)
      ..lineTo(w * 0.78, h * 0.44)
      ..lineTo(w * 0.78, h * 0.86)
      ..lineTo(w * 0.22, h * 0.86)
      ..close();

    final door = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.38, h * 0.56, w * 0.24, h * 0.30),
      Radius.circular(w * 0.04),
    );

    // Draw house
    canvas.drawPath(body, fill);
    canvas.drawPath(roof, fill);
    canvas.drawPath(body, outline);
    canvas.drawPath(roof, outline);

    // Draw door cutout
    canvas.drawRRect(door, Paint()..color = outlineColor);
  }

  @override
  bool shouldRepaint(_HomePainter oldDelegate) =>
      color != oldDelegate.color || outlineColor != oldDelegate.outlineColor;
}

/// Crisp, pixel-art style Group / Team icon for Join Game.
class PixelGroupIcon extends StatelessWidget {
  const PixelGroupIcon({
    super.key,
    this.size = 28,
    this.color = const Color(0xFFFFD1A9),
    this.outlineColor = const Color(0xFF381F13),
  });

  final double size;
  final Color color;
  final Color outlineColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _GroupPainter(color: color, outlineColor: outlineColor),
    );
  }
}

class _GroupPainter extends CustomPainter {
  const _GroupPainter({required this.color, required this.outlineColor});

  final Color color;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()..color = color;
    final outline = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, w * 0.07)
      ..strokeJoin = StrokeJoin.round;

    // Center chef
    canvas.drawCircle(Offset(w * 0.50, h * 0.32), w * 0.16, fill);
    canvas.drawCircle(Offset(w * 0.50, h * 0.32), w * 0.16, outline);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.28, h * 0.52, w * 0.44, h * 0.38), Radius.circular(w * 0.08)),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.28, h * 0.52, w * 0.44, h * 0.38), Radius.circular(w * 0.08)),
      outline,
    );

    // Left chef
    canvas.drawCircle(Offset(w * 0.22, h * 0.38), w * 0.13, fill);
    canvas.drawCircle(Offset(w * 0.22, h * 0.38), w * 0.13, outline);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.56, w * 0.28, h * 0.34), Radius.circular(w * 0.06)),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.56, w * 0.28, h * 0.34), Radius.circular(w * 0.06)),
      outline,
    );

    // Right chef
    canvas.drawCircle(Offset(w * 0.78, h * 0.38), w * 0.13, fill);
    canvas.drawCircle(Offset(w * 0.78, h * 0.38), w * 0.13, outline);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.64, h * 0.56, w * 0.28, h * 0.34), Radius.circular(w * 0.06)),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.64, h * 0.56, w * 0.28, h * 0.34), Radius.circular(w * 0.06)),
      outline,
    );
  }

  @override
  bool shouldRepaint(_GroupPainter oldDelegate) =>
      color != oldDelegate.color || outlineColor != oldDelegate.outlineColor;
}

/// Crisp, pixel-art style Gold Coin.
class PixelCoinIcon extends StatelessWidget {
  const PixelCoinIcon({
    super.key,
    this.size = 20,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: const _CoinPainter(),
    );
  }
}

class _CoinPainter extends CustomPainter {
  const _CoinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = math.min(w, h) * 0.46;

    // Outer dark outline
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF26190B),
    );

    // Gold rim
    canvas.drawCircle(
      center,
      radius - (w * 0.07),
      Paint()..color = const Color(0xFFFBBF24),
    );

    // Inner bevel / darker gold ring
    canvas.drawCircle(
      center,
      radius * 0.65,
      Paint()
        ..color = const Color(0xFFD97706)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, w * 0.08),
    );

    // Center disc
    canvas.drawCircle(
      center,
      radius * 0.52,
      Paint()..color = const Color(0xFFFDE68A),
    );

    // Shiny specular highlight on upper left
    final shinePaint = Paint()..color = Colors.white;
    canvas.drawRect(
      Rect.fromLTWH(center.dx - radius * 0.45, center.dy - radius * 0.45, w * 0.16, h * 0.16),
      shinePaint,
    );
  }

  @override
  bool shouldRepaint(_CoinPainter oldDelegate) => false;
}

/// Crisp, pixel-art style mechanical Gear icon for Settings.
class PixelGearIcon extends StatelessWidget {
  const PixelGearIcon({
    super.key,
    this.size = 24,
    this.color = const Color(0xFFFFF1D0),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _GearPainter(color: color),
    );
  }
}

class _GearPainter extends CustomPainter {
  const _GearPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final r = math.min(w, h) * 0.42;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Draw 6 gear cogs/teeth
    for (var i = 0; i < 6; i++) {
      final angle = (i * math.pi / 3);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(r * 0.95, 0), width: w * 0.22, height: h * 0.22),
          Radius.circular(w * 0.04),
        ),
        paint,
      );
      canvas.restore();
    }

    // Outer wheel
    canvas.drawCircle(center, r * 0.78, paint);

    // Inner cut-out hole
    canvas.drawCircle(
      center,
      r * 0.32,
      Paint()
        ..color = const Color(0xFF1F2338)
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_GearPainter oldDelegate) => color != oldDelegate.color;
}

/// Crisp, pixel-art style Lightbulb icon for "How it works".
class PixelBulbIcon extends StatelessWidget {
  const PixelBulbIcon({
    super.key,
    this.size = 24,
    this.color = const Color(0xFFFBBF24),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _BulbPainter(color: color),
    );
  }
}

class _BulbPainter extends CustomPainter {
  const _BulbPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()..color = color;
    final outline = Paint()
      ..color = const Color(0xFF2B210F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.08)
      ..strokeCap = StrokeCap.round;

    final bulbPath = Path()
      ..moveTo(w * 0.32, h * 0.68)
      ..cubicTo(w * 0.12, h * 0.50, w * 0.14, h * 0.20, w * 0.50, h * 0.14)
      ..cubicTo(w * 0.86, h * 0.20, w * 0.88, h * 0.50, w * 0.68, h * 0.68)
      ..close();

    canvas.drawPath(bulbPath, fill);
    canvas.drawPath(bulbPath, outline);

    // Base screw
    final screwRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.38, h * 0.72, w * 0.24, h * 0.18),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(screwRect, Paint()..color = const Color(0xFF94A3B8));
    canvas.drawRRect(screwRect, outline);
  }

  @override
  bool shouldRepaint(_BulbPainter oldDelegate) => color != oldDelegate.color;
}

/// Cutlery icon (fork & knife) for the bottom branding rail.
class PixelCutleryIcon extends StatelessWidget {
  const PixelCutleryIcon({
    super.key,
    this.size = 18,
    this.color = const Color(0xFF6B7280),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.restaurant_rounded,
      size: size,
      color: color,
    );
  }
}

/// Pixel Heart icon.
class PixelHeartIcon extends StatelessWidget {
  const PixelHeartIcon({
    super.key,
    this.size = 16,
    this.color = const Color(0xFFEF4444),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.favorite_rounded,
      size: size,
      color: color,
    );
  }
}

/// Physical keyboard keycap badge (e.g. `[ W A S D ]`, `[ SPACE ]`, `[ ESC ]`).
class PixelKeycap extends StatelessWidget {
  const PixelKeycap({
    super.key,
    required this.label,
    this.fontSize = 9.5,
  });

  final String label;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2235),
        border: Border.all(color: const Color(0xFF434C6D), width: 1.5),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x990A0C16),
            offset: Offset(0, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: const Color(0xFFFFF1D0),
          fontFamily: 'monospace',
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Uncontained full-body character sprite without circular frame or background.
class PixelCharacterSprite extends StatelessWidget {
  const PixelCharacterSprite({
    super.key,
    required this.avatarId,
    this.height = 58,
  });

  final String avatarId;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (avatarId == 'human') {
      return SizedBox(
        width: height * 0.85,
        height: height,
        child: _HumanChefAvatar(size: height),
      );
    }

    // In assets/images/characters/$avatarId.png, cell [0, 0] is 48x48.
    // The character body occupies x: 8..38 (w=30) and y: 9..48 (h=39).
    const spriteW = 30.0;
    const spriteH = 39.0;
    final scale = height / spriteH;
    final width = spriteW * scale;

    return SizedBox(
      width: width,
      height: height,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned(
              left: -8.0 * scale,
              top: -9.0 * scale,
              width: 192.0 * scale,
              height: 288.0 * scale,
              child: Image.asset(
                'assets/images/characters/$avatarId.png',
                width: 192.0 * scale,
                height: 288.0 * scale,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar portrait thumbnail that crops tightly on the character's face, ears, and chef hat.
class PixelAvatarWidget extends StatelessWidget {
  const PixelAvatarWidget({
    super.key,
    required this.avatarId,
    this.size = 32,
    this.showBorder = true,
  });

  final String avatarId;
  final double size;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    Widget content;

    switch (avatarId) {
      case 'cat':
      case 'dog':
      case 'raccoon':
      case 'chicken':
        content = _CharacterSpriteAvatar(
          asset: 'assets/images/characters/$avatarId.png',
          size: size,
          avatarId: avatarId,
        );
        break;
      case 'human':
      default:
        content = _HumanChefAvatar(size: size);
        break;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF272C42),
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(color: const Color(0xFF4C5880), width: 1.5)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Center(child: content),
    );
  }
}

class _CharacterSpriteAvatar extends StatelessWidget {
  const _CharacterSpriteAvatar({
    required this.asset,
    required this.size,
    required this.avatarId,
  });

  final String asset;
  final double size;
  final String avatarId;

  @override
  Widget build(BuildContext context) {
    // Zoom in on the portrait (head, chef hat, face, ears, whiskers) of the character.
    // In cell [0,0] (48x48) of the 192x288 sprite sheet:
    // - Chef hat top is at y ~ 9..11
    // - Eyes, face, cheeks are at y ~ 16..28
    // - Neck/collar is at y ~ 31..33
    // - Horizontal center is at x = 23.0
    // A 24x24 crop window centered at (23.0, 21.0) captures the portrait
    // so it fills the circular avatar edge-to-edge as a true portrait.
    const cropSize = 24.0;
    final scale = size / cropSize;
    final sheetW = 192.0 * scale;
    final sheetH = 288.0 * scale;

    double centerX = 23.0;
    double centerY = 21.0;
    if (avatarId == 'raccoon') {
      centerX = 23.0;
      centerY = 20.0;
    } else if (avatarId == 'chicken') {
      centerX = 23.0;
      centerY = 19.5;
    }

    final dx = (size / 2.0) - (centerX * scale);
    final dy = (size / 2.0) - (centerY * scale);

    return SizedBox(
      width: size,
      height: size,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned(
              left: dx,
              top: dy,
              width: sheetW,
              height: sheetH,
              child: Image.asset(
                asset,
                width: sheetW,
                height: sheetH,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HumanChefAvatar extends StatelessWidget {
  const _HumanChefAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: const _HumanAvatarPainter(),
    );
  }
}

class _HumanAvatarPainter extends CustomPainter {
  const _HumanAvatarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Brown hair
    final hairPaint = Paint()..color = const Color(0xFF5A3825);
    canvas.drawCircle(Offset(w * 0.5, h * 0.48), w * 0.40, hairPaint);

    // Skin face
    final skinPaint = Paint()..color = const Color(0xFFFFDBAC);
    canvas.drawCircle(Offset(w * 0.5, h * 0.56), w * 0.32, skinPaint);

    // Hair bangs
    canvas.drawRect(
      Rect.fromLTWH(w * 0.22, h * 0.32, w * 0.56, h * 0.20),
      hairPaint,
    );

    // Eyes
    final eyePaint = Paint()..color = const Color(0xFF1E1B2E);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.35, h * 0.54, w * 0.09, h * 0.12),
      eyePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.56, h * 0.54, w * 0.09, h * 0.12),
      eyePaint,
    );

    // Blush
    final blushPaint = Paint()
      ..color = const Color(0xFFFF8B8B).withValues(alpha: 0.6);
    canvas.drawCircle(Offset(w * 0.28, h * 0.64), w * 0.06, blushPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.64), w * 0.06, blushPaint);

    // Chef hat top
    final hatPaint = Paint()..color = Colors.white;
    final hatOutline = Paint()
      ..color = const Color(0xFF1E1B2E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, w * 0.06);

    final hatPath = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.20),
          width: w * 0.58,
          height: h * 0.32,
        ),
      );
    canvas.drawPath(hatPath, hatPaint);
    canvas.drawPath(hatPath, hatOutline);
  }

  @override
  bool shouldRepaint(_HumanAvatarPainter oldDelegate) => false;
}
