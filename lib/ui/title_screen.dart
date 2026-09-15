import 'package:flutter/foundation.dart' show kIsWeb;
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
        children: const [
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
                  Color(0x44171527),
                  Color(0xAA171527),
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LandingContent extends StatelessWidget {
  const _LandingContent({required this.availableWidth});

  final double availableWidth;

  @override
  Widget build(BuildContext context) {
    final compact = availableWidth < 820;
    final horizontalPadding = compact ? 22.0 : 62.0;

    return SingleChildScrollView(
      padding:
          EdgeInsets.fromLTRB(horizontalPadding, 18, horizontalPadding, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _topRail(context, compact),
              SizedBox(height: compact ? 30 : 72),
              if (compact)
                _heroCopy(context, availableWidth - horizontalPadding * 2)
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      flex: 6,
                      child: _heroCopy(context, 440),
                    ),
                    const SizedBox(width: 48),
                    const Expanded(flex: 4, child: _ShiftPreview()),
                  ],
                ),
              if (compact) ...[
                const SizedBox(height: 28),
                const _ShiftPreview(),
              ],
              const SizedBox(height: 54),
              _footerRail(compact),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topRail(BuildContext context, bool compact) {
    return Row(
      children: [
        const Text(
          'CHAOS KITCHEN',
          style: TextStyle(
            color: KitchenPalette.cream,
            fontFamily: 'monospace',
            fontSize: 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.4,
          ),
        ),
        const Spacer(),
        if (!compact)
          const Text(
            'WORLD 1  /  SOLO CAMPAIGN',
            style: TextStyle(
              color: KitchenPalette.mint,
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        const SizedBox(width: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: KitchenPalette.ink.withValues(alpha: 0.72),
            border:
                Border.all(color: KitchenPalette.mint.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 7,
                height: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: KitchenPalette.mint,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              SizedBox(width: 8),
              Text(
                'SERVICE IS OPEN',
                style: TextStyle(
                  color: KitchenPalette.cream,
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heroCopy(BuildContext context, double width) {
    final buttonWidth = width.clamp(240.0, 340.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: width.clamp(270.0, 430.0).toDouble(),
          child: Image.asset(
            'assets/logo/chaos-kitchen-logo.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'One chef. Seven shifts. Zero room for panic.',
          style: TextStyle(
            color: KitchenPalette.cream,
            fontFamily: 'monospace',
            fontSize: 18,
            height: 1.35,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 18),
        const Row(
          children: [
            _MiniStat(value: '7', label: 'shifts'),
            SizedBox(width: 24),
            _MiniStat(value: '3★', label: 'to master'),
            SizedBox(width: 24),
            _MiniStat(value: '1P', label: 'your station'),
          ],
        ),
        const SizedBox(height: 28),
        const Text(
          '1 PLAYER',
          style: TextStyle(
            color: KitchenPalette.butter,
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 7),
        PixelButton(
          label: 'START SOLO SHIFT',
          semanticLabel: 'Start solo shift',
          icon: Icons.play_arrow_rounded,
          width: buttonWidth,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const LevelSelectScreen(playerCount: 1),
            ),
          ),
        ),
        const SizedBox(height: 13),
        PixelButton(
          label: '2 PLAYERS',
          semanticLabel: 'Start local two player shift',
          primary: false,
          icon: Icons.people_alt_outlined,
          width: buttonWidth,
          height: 70,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const LevelSelectScreen(playerCount: 2),
            ),
          ),
        ),
        if (!kIsWeb) ...[
          const SizedBox(height: 13),
          PixelButton(
            label: 'MULTIPLAYER',
            semanticLabel: 'Open multiplayer',
            primary: false,
            width: buttonWidth,
            height: 64,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const MultiplayerMenuScreen(),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _footerRail(bool compact) {
    return Wrap(
      alignment: compact ? WrapAlignment.start : WrapAlignment.spaceBetween,
      runSpacing: 12,
      spacing: 14,
      children: const [
        _ControlHint(keyLabel: 'WASD', label: 'move'),
        _ControlHint(keyLabel: 'SPACE', label: 'interact'),
        _ControlHint(keyLabel: 'SHIFT', label: 'throw'),
        _ControlHint(keyLabel: 'ALT', label: 'dash'),
        Text(
          'Chop  /  cook  /  serve  /  survive',
          style: TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ShiftPreview extends StatelessWidget {
  const _ShiftPreview();

  @override
  Widget build(BuildContext context) {
    return PixelPanel(
      color: KitchenPalette.ink.withValues(alpha: 0.82),
      borderColor: KitchenPalette.ember.withValues(alpha: 0.55),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tonight’s board',
                      style: TextStyle(
                        color: KitchenPalette.cream,
                        fontFamily: 'monospace',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Clear the rush. Earn your stars.',
                      style: TextStyle(
                        color: KitchenPalette.smoke,
                        fontFamily: 'monospace',
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              PixelSticker(source: PixelStickers.pin, size: Size(52, 66)),
            ],
          ),
          const SizedBox(height: 20),
          const _PreviewRow(
              label: 'First Shift',
              detail: 'salad + burger',
              color: KitchenPalette.mint),
          const SizedBox(height: 10),
          const _PreviewRow(
              label: 'Dishes Kitchen',
              detail: 'ramen + sushi',
              color: KitchenPalette.butter),
          const SizedBox(height: 10),
          const _PreviewRow(
              label: 'Dinner Inferno',
              detail: 'boss rush',
              color: KitchenPalette.tomato),
          const SizedBox(height: 18),
          const PixelMeter(value: 0.16, color: KitchenPalette.mint, height: 7),
          const SizedBox(height: 8),
          const Text(
            'YOUR BOARD IS WARMING UP',
            style: TextStyle(
              color: KitchenPalette.mint,
              fontFamily: 'monospace',
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow(
      {required this.label, required this.detail, required this.color});

  final String label;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 8, height: 8, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: KitchenPalette.cream,
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          detail,
          style: const TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: KitchenPalette.butter,
            fontFamily: 'monospace',
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
          ),
        ),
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
