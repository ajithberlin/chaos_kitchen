import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game_brand.dart';
import '../components/game_top_bar.dart';
import '../components/menu_action_card.dart';
import '../components/pixel_icons.dart';
import '../dialogs/how_it_works_dialog.dart';
import '../pixel_ui.dart';
import 'host_lobby_screen.dart';
import 'join_lobby_screen.dart';

/// The party-entry screen: open a room or join one from the same fixed game viewport.
class MultiplayerMenuScreen extends StatelessWidget {
  const MultiplayerMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Clean AI pixel kitchen background (chefs cooking, warm lighting, chalkboard)
          Image.asset(
            'assets/images/hero/multiplayer_bg.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.none,
            errorBuilder: (_, __, ___) => Image.asset(
              GameBrand.hero,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.none,
            ),
          ),
          // Dark gradient vignette on left for UI readability
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xF8141224),
                  Color(0xE8141224),
                  Color(0x75141224),
                  Color(0x18141224),
                ],
                stops: [0, 0.44, 0.72, 1],
              ),
            ),
          ),
          // Subtle retro grid lines
          CustomPaint(painter: _MultiplayerGridPainter()),
          // Content
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxWidth < 980 || constraints.maxHeight < 540;

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 18 : 42,
                    compact ? 12 : 20,
                    compact ? 18 : 42,
                    compact ? 12 : 18,
                  ),
                  child: Column(
                    children: [
                      // Reusable Top Bar with Back, Title, Profile Pill & Settings
                      GameTopBar(
                        title: 'MULTIPLAYER',
                        subtitle: 'CO-OP KITCHEN',
                        compact: compact,
                        onBack: () => Navigator.of(context).pop(),
                      ),
                      SizedBox(height: compact ? 12 : 24),
                      // Main Content Body
                      Expanded(
                        child: _MenuContent(compact: compact),
                      ),
                      // Bottom Branding & Kitten Mascot Rail
                      _BottomRail(compact: compact),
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

class _MenuContent extends StatelessWidget {
  const _MenuContent({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(compact ? 680.0 : 820.0, constraints.maxWidth);

        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Tag Row: Party Entry badge + How It Works Chip
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE87A1E).withValues(alpha: 0.16),
                        border: Border.all(
                          color: const Color(0xFFE87A1E).withValues(alpha: 0.65),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Text(
                        'PARTY ENTRY',
                        style: TextStyle(
                          color: Color(0xFFF9C74F),
                          fontFamily: 'monospace',
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Small Chip for How it works -> opens popover dialog
                    HowItWorksChip(
                      onTap: () => HowItWorksDialog.show(context),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 10 : 16),
                // Play With Friends Header
                Text(
                  'PLAY WITH FRIENDS',
                  style: TextStyle(
                    color: const Color(0xFFFFF1D0),
                    fontFamily: 'monospace',
                    fontSize: compact ? 26 : 40,
                    fontWeight: FontWeight.w900,
                    letterSpacing: compact ? 1.4 : 2.2,
                    height: 1.05,
                  ),
                ),
                SizedBox(height: compact ? 6 : 10),
                // Subtitle
                Text(
                  'Up to 6 cooks in one kitchen, host included.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFF9C9AB4),
                    fontFamily: 'monospace',
                    fontSize: compact ? 11 : 13.5,
                    height: 1.35,
                  ),
                ),
                SizedBox(height: compact ? 18 : 28),
                // Action Cards Row (HOST GAME & JOIN GAME)
                Row(
                  children: [
                    Expanded(
                      child: ChoiceCard(
                        icon: const PixelHomeIcon(
                          size: 26,
                          color: Color(0xFFD8F3DC),
                          outlineColor: Color(0xFF143825),
                        ),
                        title: 'HOST GAME',
                        subtitle: 'Open a room and show a QR code',
                        primaryColor: const Color(0xFF143525),
                        accentColor: const Color(0xFF52B788),
                        iconBgColor: const Color(0xFF0F261B),
                        compact: compact,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const HostLobbyScreen(),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 12 : 18),
                    Expanded(
                      child: ChoiceCard(
                        icon: const PixelGroupIcon(
                          size: 26,
                          color: Color(0xFFFFD8C2),
                          outlineColor: Color(0xFF381F13),
                        ),
                        title: 'JOIN GAME',
                        subtitle: 'Scan the host QR or pick a nearby room',
                        primaryColor: const Color(0xFF3D2115),
                        accentColor: const Color(0xFFD97706),
                        iconBgColor: const Color(0xFF2C170E),
                        compact: compact,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const JoinLobbyScreen(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BottomRail extends StatelessWidget {
  const _BottomRail({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Sitting kitten mascot with heart and speech bubble
        const _SittingKittenSpeechBubble(),
        const Spacer(),
        // Center/Right Cutlery Tagline
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 1,
              color: const Color(0xFF4C5270),
            ),
            const SizedBox(width: 8),
            const PixelCutleryIcon(size: 16, color: Color(0xFF8A90AF)),
            const SizedBox(width: 8),
            Container(
              width: 24,
              height: 1,
              color: const Color(0xFF4C5270),
            ),
            const SizedBox(width: 12),
            Text(
              'COOK  •  SERVE  •  HAVE FUN  •  TOGETHER',
              style: TextStyle(
                color: const Color(0xFF8A90AF),
                fontFamily: 'monospace',
                fontSize: compact ? 9 : 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Charming sitting kitten with heart and speech bubble ("Good food is better together!").
class _SittingKittenSpeechBubble extends StatelessWidget {
  const _SittingKittenSpeechBubble();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Standing cat chef mascot (no outer circle, larger sprite)
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelHeartIcon(size: 16),
            SizedBox(height: 3),
            PixelCharacterSprite(
              avatarId: 'cat',
              height: 58,
            ),
          ],
        ),
        const SizedBox(width: 10),
        // Speech bubble
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1E30).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF434C6D), width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                offset: Offset(0, 2),
                blurRadius: 4,
              ),
            ],
          ),
          child: const Text(
            'Good food\nis better\ntogether!',
            style: TextStyle(
              color: Color(0xFFFFF1D0),
              fontFamily: 'monospace',
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}

class _MultiplayerGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0x0CFFF1D0)
      ..strokeWidth = 1;
    const grid = 36.0;
    for (var x = 0.0; x < size.width; x += grid) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += grid) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
