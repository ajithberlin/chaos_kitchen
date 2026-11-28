import 'package:flutter/material.dart';

import '../../game_brand.dart';
import '../components/game_top_bar.dart';
import '../pixel_ui.dart';

/// Shared scaffolding for every multiplayer screen so the room flow matches the
/// home screen: the same kitchen backdrop, left-hand scrim, retro grid and
/// pixel top bar with the profile and settings controls.
class MultiplayerShell extends StatelessWidget {
  const MultiplayerShell({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            GameBrand.hero,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.none,
            errorBuilder: (_, __, ___) => Image.asset(
              'assets/images/hero/multiplayer_bg.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.none,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: KitchenPalette.ink),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xF5141224),
                  Color(0xDC141224),
                  Color(0x40141224),
                  Color(0x80141224),
                ],
                stops: [0, 0.40, 0.75, 1],
              ),
            ),
          ),
          CustomPaint(painter: _ShellGridPainter()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxWidth < 900 || constraints.maxHeight < 540;
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 16 : 36,
                    compact ? 10 : 18,
                    compact ? 16 : 36,
                    compact ? 8 : 14,
                  ),
                  child: Column(
                    children: [
                      GameTopBar(
                        title: title,
                        subtitle: subtitle,
                        compact: compact,
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                      SizedBox(height: compact ? 10 : 16),
                      Expanded(child: child),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Raised pixel panel shared by the lobby, join and host screens.
class MultiplayerPanel extends StatelessWidget {
  const MultiplayerPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accent = KitchenPalette.ember,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: KitchenPalette.inkSoft.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            offset: const Offset(0, 4),
            blurRadius: 8,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Small uppercase label used above grouped controls.
class MultiplayerSectionLabel extends StatelessWidget {
  const MultiplayerSectionLabel({
    super.key,
    required this.label,
    this.icon,
    this.color = KitchenPalette.butter,
  });

  final String label;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
        ],
        Text(
          label,
          style: TextStyle(
            color: color,
            fontFamily: 'monospace',
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }
}

class _ShellGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = KitchenPalette.cream.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    const grid = 32.0;
    for (var x = 0.0; x < size.width; x += grid) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += grid) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
