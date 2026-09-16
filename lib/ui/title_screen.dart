import 'package:flutter/material.dart';

import '../game/systems/audio_manager.dart';
import 'level_select.dart';
import 'multiplayer/multiplayer_menu.dart';
import 'pixel_ui.dart';

/// Landing screen for the solo-first Chaos Kitchen experience.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  @override
  void initState() {
    super.initState();
    AudioManager.instance.playBgm(AudioManager.bgmMenu);
  }

  @override
  void dispose() {
    AudioManager.instance.stopBgm();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/hero/chaos_kitchen_hero.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.none,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xF2171527),
                  Color(0xD4171527),
                  Color(0x55171527),
                  Color(0x99171527),
                ],
                stops: [0, 0.38, 0.72, 1],
              ),
            ),
          ),
          CustomPaint(painter: _BackdropTexturePainter()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => _LandingContent(
                availableWidth: constraints.maxWidth,
                availableHeight: constraints.maxHeight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A fixed composition scaled into the viewport so the landing screen never
/// becomes a second scrollable page on short displays.
class _LandingContent extends StatelessWidget {
  const _LandingContent({
    required this.availableWidth,
    required this.availableHeight,
  });

  final double availableWidth;
  final double availableHeight;

  @override
  Widget build(BuildContext context) {
    final compact = availableWidth < 820;
    final horizontalPadding = compact ? 18.0 : 54.0;
    final composition = compact
        ? const SizedBox(width: 460, height: 680, child: _CompactLanding())
        : const SizedBox(width: 1120, height: 560, child: _WideLanding());

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 16,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (availableWidth - horizontalPadding * 2).clamp(1, 1200),
            maxHeight: (availableHeight - 32).clamp(1, 900),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: composition,
          ),
        ),
      ),
    );
  }
}

class _WideLanding extends StatelessWidget {
  const _WideLanding();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _TopRail(),
        const Spacer(),
        const _Logo(width: 330),
        const SizedBox(height: 22),
        const _CampaignLabel(),
        const SizedBox(height: 10),
        Row(
          children: [
            PixelButton(
              label: 'START SHIFT',
              semanticLabel: 'Start solo shift',
              icon: Icons.play_arrow_rounded,
              width: 280,
              height: 76,
              onPressed: () => _startSoloShift(context),
            ),
            const SizedBox(width: 14),
            PixelButton(
              label: 'MULTIPLAYER',
              semanticLabel: 'Open multiplayer menu',
              icon: Icons.groups_rounded,
              primary: false,
              width: 280,
              height: 76,
              onPressed: () => _openMultiplayer(context),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'WORLD 1  /  FIRST SHIFT',
          style: TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const Spacer(),
        const _ControlsRail(),
      ],
    );
  }
}

class _CompactLanding extends StatelessWidget {
  const _CompactLanding();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TopRail(),
        const Spacer(),
        const Center(child: _Logo(width: 270)),
        const SizedBox(height: 18),
        const Center(child: _CampaignLabel()),
        const SizedBox(height: 8),
        Center(
          child: PixelButton(
            label: 'START SHIFT',
            semanticLabel: 'Start solo shift',
            icon: Icons.play_arrow_rounded,
            width: 350,
            height: 70,
            onPressed: () => _startSoloShift(context),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: PixelButton(
            label: 'MULTIPLAYER',
            semanticLabel: 'Open multiplayer menu',
            icon: Icons.groups_rounded,
            primary: false,
            width: 350,
            height: 70,
            onPressed: () => _openMultiplayer(context),
          ),
        ),
        const Spacer(),
        const Center(child: _ControlsRail()),
      ],
    );
  }
}

void _startSoloShift(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const LevelSelectScreen(playerCount: 1),
    ),
  );
}

void _openMultiplayer(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const MultiplayerMenuScreen(),
    ),
  );
}

class _TopRail extends StatelessWidget {
  const _TopRail();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Text(
          'CHAOS KITCHEN',
          style: TextStyle(
            color: KitchenPalette.cream,
            fontFamily: 'monospace',
            fontSize: 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.4,
          ),
        ),
        Spacer(),
        Text(
          'WORLD 1',
          style: TextStyle(
            color: KitchenPalette.mint,
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Image.asset(
        'assets/logo/chaos-kitchen-logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
      ),
    );
  }
}

class _CampaignLabel extends StatelessWidget {
  const _CampaignLabel();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'SOLO CAMPAIGN',
      style: TextStyle(
        color: KitchenPalette.butter,
        fontFamily: 'monospace',
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
      ),
    );
  }
}

class _ControlsRail extends StatelessWidget {
  const _ControlsRail();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ControlHint(keyLabel: 'WASD', label: 'MOVE'),
        SizedBox(width: 18),
        _ControlHint(keyLabel: 'SPACE', label: 'USE'),
      ],
    );
  }
}

class _ControlHint extends StatelessWidget {
  const _ControlHint({required this.keyLabel, required this.label});

  final String keyLabel;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: KitchenPalette.ink.withValues(alpha: 0.86),
            border:
                Border.all(color: KitchenPalette.cream.withValues(alpha: 0.32)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            keyLabel,
            style: const TextStyle(
              color: KitchenPalette.cream,
              fontFamily: 'monospace',
              fontSize: 9,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _BackdropTexturePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = KitchenPalette.cream.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 32) {
      canvas.drawLine(Offset.zero + Offset(0, x), Offset(size.width, x), paint);
    }
    for (var y = 0.0; y < size.height; y += 32) {
      canvas.drawLine(Offset(y, 0), Offset(y, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_BackdropTexturePainter oldDelegate) => false;
}
