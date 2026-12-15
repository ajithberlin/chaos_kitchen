import 'package:flutter/material.dart';

import '../game/systems/audio_manager.dart';
import '../game/systems/profile_settings_service.dart';
import '../game_brand.dart';
import '../net/net_config.dart';
import 'components/game_top_bar.dart';
import 'components/menu_action_card.dart';
import 'components/pixel_icons.dart';
import 'level_select.dart';
import 'multiplayer/multiplayer_menu.dart';
import 'pixel_ui.dart';

/// Landing screen for the solo-first kOZ Kitchen experience.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  @override
  void initState() {
    super.initState();
    final service = ProfileSettingsService.instance;
    if (!service.muted) {
      AudioManager.instance
          .playBgm(AudioManager.bgmMenu, volume: service.bgmVolume);
    }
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
          // High-resolution clean pixel background
          Image.asset(
            GameBrand.hero,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.none,
            errorBuilder: (_, __, ___) => Image.asset(
              GameBrand.forest,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.none,
            ),
          ),
          // Dark gradient vignette on the left for contrast and readability
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0x77110826),
                  Color(0x52110826),
                  Color(0x00110826),
                  Color(0x13110826),
                ],
                stops: [0, 0.30, 0.52, 1],
              ),
            ),
          ),
          if (MediaQuery.sizeOf(context).aspectRatio < 1.3)
            const ColoredBox(color: Color(0x86170829)),
          // Content layer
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
    final compact =
        availableWidth < 820 && availableWidth < availableHeight * 1.3;
    final horizontalPadding = compact ? 18.0 : 44.0;
    final composition = compact
        ? const SizedBox(width: 460, height: 680, child: _CompactLanding())
        : const SizedBox(width: 1140, height: 580, child: _WideLanding());

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 14,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (availableWidth - horizontalPadding * 2).clamp(1, 1200),
            maxHeight: (availableHeight - 28).clamp(1, 920),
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
        // Top Rail with Title/Subtitle on Left, Profile + Settings on Right
        const GameTopBar(
          title: GameBrand.title,
          subtitle: 'COOK • SERVE • TOGETHER',
        ),
        const Spacer(),
        // Main Left Content Column
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Mascot Logo
            const _Logo(width: 336),
            const SizedBox(height: 10),
            // Tagline
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Text(
                'A pinch of magic in every dish!',
                style: TextStyle(
                  color: Color(0xFFFFEDC1),
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 22),
            // Solo Campaign Section Label
            const _CampaignLabel(),
            const SizedBox(height: 10),
            // Start Shift Primary Button
            PrimaryHeroButton(
              label: 'START SHIFT',
              icon: const PixelChefHatIcon(
                size: 26,
                color: Colors.white,
                outlineColor: Color(0xFF1E1B2E),
              ),
              primary: true,
              width: 320,
              height: 62,
              semanticsLabel: 'Start solo shift',
              onPressed: () => _startSoloShift(context),
            ),
            const SizedBox(height: 12),
            // Multiplayer Secondary Button (unavailable on web: no raw sockets)
            if (isMultiplayerSupported)
              PrimaryHeroButton(
                label: 'MULTIPLAYER',
                icon: const PixelMultiplayerIcon(
                  size: 26,
                  color: Color(0xFFFFF1D0),
                  outlineColor: Color(0xFF161826),
                ),
                primary: false,
                width: 320,
                height: 62,
                semanticsLabel: 'Open multiplayer menu',
                onPressed: () => _openMultiplayer(context),
              ),
          ],
        ),
        const Spacer(),
        // Bottom Rail: Controls on Left (desktop views only), District on Right
        Row(
          children: [
            if (!isMobileView(context)) ...[
              const _ControlsRail(),
              const Spacer(),
            ],
            if (isMobileView(context)) const Spacer(),
            const DecoratedBox(
              decoration: BoxDecoration(
                  color: Color(0xd8101024),
                  borderRadius: BorderRadius.all(Radius.circular(4))),
              child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    'WORLD 1  |  GOLDEN BRICK ROAD',
                    style: TextStyle(
                      color: Color(0xFFFFE6A1),
                      fontFamily: 'monospace',
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  )),
            ),
          ],
        ),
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
        const GameTopBar(
          title: GameBrand.title,
          subtitle: 'COOK • SERVE • TOGETHER',
          compact: true,
        ),
        const Spacer(),
        const Center(child: _Logo(width: 250)),
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'A pinch of magic in every dish!',
            style: TextStyle(
              color: Color(0xFFFFEDC1),
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Center(child: _CampaignLabel()),
        const SizedBox(height: 10),
        Center(
          child: PrimaryHeroButton(
            label: 'START SHIFT',
            icon: const PixelChefHatIcon(size: 24),
            primary: true,
            width: 340,
            height: 62,
            semanticsLabel: 'Start solo shift',
            onPressed: () => _startSoloShift(context),
          ),
        ),
        const SizedBox(height: 12),
        if (isMultiplayerSupported)
          Center(
            child: PrimaryHeroButton(
              label: 'MULTIPLAYER',
              icon: const PixelMultiplayerIcon(size: 24),
              primary: false,
              width: 340,
              height: 62,
              semanticsLabel: 'Open multiplayer menu',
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
  if (!isMultiplayerSupported) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const MultiplayerMenuScreen(),
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TweenAnimationBuilder<double>(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 650),
        tween: Tween(begin: .88, end: 1),
        curve: Curves.easeOutBack,
        builder: (_, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Image.asset(
          GameBrand.logo,
          height: width / 2,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.none,
        ),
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
        letterSpacing: 1.8,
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
        _ControlHint(keyLabel: 'W A S D', label: 'MOVE'),
        SizedBox(width: 14),
        _ControlHint(keyLabel: 'SPACE', label: 'USE'),
        SizedBox(width: 14),
        _ControlHint(keyLabel: 'ESC', label: 'MENU'),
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
        PixelKeycap(label: keyLabel, fontSize: 9),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            color: KitchenPalette.smoke,
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }
}
