import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../pixel_ui.dart';
import 'host_lobby_screen.dart';
import 'join_lobby_screen.dart';

/// The party-entry screen: open a room or join one from the same fixed game
/// viewport. The page deliberately has no vertical scroll surface.
class MultiplayerMenuScreen extends StatelessWidget {
  const MultiplayerMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxWidth < 980 || constraints.maxHeight < 540;

            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _MultiplayerBackdropPainter()),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0xF8171527),
                        Color(0xE8171527),
                        Color(0x80171527),
                        Color(0x14171527),
                      ],
                      stops: [0, 0.42, 0.72, 1],
                    ),
                  ),
                ),
                Positioned(
                  right: compact ? -24 : 28,
                  top: compact ? 76 : 74,
                  bottom: compact ? 34 : 36,
                  width: compact ? 238 : 410,
                  child: IgnorePointer(
                    child: Image.asset(
                      'assets/images/ui/generated/chaos_kitchen_chef_sticker_v2.png',
                      key: const ValueKey('multiplayer-sticker'),
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.none,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 20 : 46,
                    compact ? 12 : 20,
                    compact ? 20 : 46,
                    compact ? 14 : 20,
                  ),
                  child: Column(
                    children: [
                      _header(context, compact),
                      SizedBox(height: compact ? 10 : 18),
                      Expanded(
                        child: _MenuContent(compact: compact),
                      ),
                    ],
                  ),
                ),
              ],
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
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
          color: KitchenPalette.cream,
          style: IconButton.styleFrom(
            backgroundColor: KitchenPalette.inkSoft,
            side: const BorderSide(color: Color(0x66FFF1D0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
        SizedBox(width: compact ? 10 : 16),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MULTIPLAYER',
              style: TextStyle(
                color: KitchenPalette.cream,
                fontFamily: 'monospace',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.5,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'CO-OP KITCHEN',
              style: TextStyle(
                color: KitchenPalette.smoke,
                fontFamily: 'monospace',
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const Spacer(),
        if (!compact)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: KitchenPalette.mint.withValues(alpha: 0.12),
              border: Border.all(
                color: KitchenPalette.mint.withValues(alpha: 0.55),
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'UP TO 6 COOKS',
              style: TextStyle(
                color: KitchenPalette.mint,
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
          ),
      ],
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
        final width = math.min(compact ? 690.0 : 1000.0, constraints.maxWidth);
        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: KitchenPalette.ember.withValues(alpha: 0.16),
                    border: Border.all(
                      color: KitchenPalette.ember.withValues(alpha: 0.5),
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'PARTY ENTRY',
                    style: TextStyle(
                      color: KitchenPalette.butter,
                      fontFamily: 'monospace',
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                SizedBox(height: compact ? 10 : 14),
                Text(
                  'PLAY WITH FRIENDS',
                  style: TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: compact ? 27 : 45,
                    fontWeight: FontWeight.w900,
                    letterSpacing: compact ? 1.5 : 2.7,
                    height: 1,
                  ),
                ),
                SizedBox(height: compact ? 6 : 9),
                Text(
                  'Up to 6 cooks in one kitchen, host included.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: KitchenPalette.smoke,
                    fontFamily: 'monospace',
                    fontSize: compact ? 11 : 14,
                    height: 1.35,
                  ),
                ),
                SizedBox(height: compact ? 14 : 26),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ChoiceCard(
                        icon: Icons.wifi_tethering_rounded,
                        title: 'HOST GAME',
                        subtitle: 'Open a room and show a QR code',
                        compact: compact,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const HostLobbyScreen(),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 10 : 14),
                    Expanded(
                      child: _ChoiceCard(
                        icon: Icons.qr_code_scanner_rounded,
                        title: 'JOIN GAME',
                        subtitle: 'Scan the host QR or pick a nearby room',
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
                SizedBox(height: compact ? 10 : 16),
                _HowItWorks(compact: compact),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChoiceCard extends StatefulWidget {
  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.compact,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_ChoiceCard> createState() => _ChoiceCardState();
}

class _ChoiceCardState extends State<_ChoiceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 12 : 17,
              vertical: widget.compact ? 12 : 16,
            ),
            decoration: BoxDecoration(
              color: _hovered
                  ? KitchenPalette.inkRaised
                  : KitchenPalette.inkSoft.withValues(alpha: 0.92),
              border: Border.all(
                color: _hovered
                    ? KitchenPalette.butter
                    : KitchenPalette.ember.withValues(alpha: 0.58),
                width: 2,
              ),
              borderRadius: BorderRadius.circular(7),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x990B0A16),
                  offset: Offset(0, 6),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: widget.compact ? 40 : 50,
                  height: widget.compact ? 40 : 50,
                  decoration: BoxDecoration(
                    color: KitchenPalette.ember.withValues(alpha: 0.16),
                    border: Border.all(
                      color: KitchenPalette.ember.withValues(alpha: 0.45),
                    ),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Icon(
                    widget.icon,
                    color: KitchenPalette.butter,
                    size: widget.compact ? 21 : 26,
                  ),
                ),
                SizedBox(width: widget.compact ? 10 : 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          color: KitchenPalette.cream,
                          fontFamily: 'monospace',
                          fontSize: widget.compact ? 13 : 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: widget.compact ? 0.8 : 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: KitchenPalette.smoke,
                          fontFamily: 'monospace',
                          fontSize: widget.compact ? 9 : 11,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_rounded,
                  color:
                      _hovered ? KitchenPalette.butter : KitchenPalette.smoke,
                  size: widget.compact ? 18 : 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 16,
        vertical: compact ? 9 : 12,
      ),
      decoration: BoxDecoration(
        color: KitchenPalette.inkSoft.withValues(alpha: 0.75),
        border: Border.all(color: const Color(0x445C5875)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            color: KitchenPalette.butter,
            size: compact ? 17 : 20,
          ),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How it works',
                  style: TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: compact ? 10 : 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Host opens a room. Friends join the same WiFi or hotspot, then scan the room QR code.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: KitchenPalette.smoke,
                    fontFamily: 'monospace',
                    fontSize: compact ? 9 : 10,
                    height: 1.35,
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

class _MultiplayerBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0x1AFFF1D0)
      ..strokeWidth = 1;
    const grid = 48.0;
    for (var x = 0.0; x < size.width; x += grid) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += grid) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final glow = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.82, size.height * 0.47),
        size.width * 0.42,
        [const Color(0x55F97316), const Color(0x00171527)],
      );
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
