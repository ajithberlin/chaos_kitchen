import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/systems/audio_manager.dart';
import 'package:chaos_kitchen/game/systems/profile_settings_service.dart';
import 'package:chaos_kitchen/ui/components/game_top_bar.dart';
import 'package:chaos_kitchen/ui/components/pixel_icons.dart';
import 'package:chaos_kitchen/ui/components/profile_pill.dart';
import 'package:chaos_kitchen/ui/components/settings_button.dart';
import 'package:chaos_kitchen/ui/dialogs/profile_dialog.dart';
import 'package:chaos_kitchen/ui/dialogs/settings_dialog.dart';
import 'package:chaos_kitchen/ui/multiplayer/multiplayer_menu.dart';
import 'package:chaos_kitchen/ui/title_screen.dart';

void main() {
  setUp(() {
    // resetAllProgress() also unmutes the audio singleton, so mute after it.
    ProfileSettingsService.instance.resetAllProgress();
    AudioManager.instance.muted = true;
  });

  group('ProfileSettingsService', () {
    test('default state and mutations work as expected', () {
      final service = ProfileSettingsService.instance;
      expect(service.chefName, 'Chef Cookie');
      expect(service.avatar, ChefAvatar.cat);
      expect(service.coins, 0);
      expect(service.level, 1);
      expect(service.chefTitle, 'Apprentice Cook');

      service.setChefName('Chef Ramsay');
      expect(service.chefName, 'Chef Ramsay');

      service.setAvatar(ChefAvatar.dog);
      expect(service.avatar, ChefAvatar.dog);

      service.addCoins(50);
      expect(service.coins, 50);

      service.addExperience(250);
      expect(service.level, 3); // 275 total XP -> level 3
      expect(service.chefTitle, 'Line Cook');

      service.setBgmVolume(0.3);
      expect(service.bgmVolume, 0.3);

      service.setMuted(true);
      expect(service.muted, isTrue);
      expect(AudioManager.instance.muted, isTrue);
    });
  });

  group('Pixel Icons & TopBar', () {
    testWidgets('renders all custom pixel icons without error', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                PixelChefHatIcon(),
                PixelMultiplayerIcon(),
                PixelHomeIcon(),
                PixelGroupIcon(),
                PixelCoinIcon(),
                PixelGearIcon(),
                PixelBulbIcon(),
                PixelCutleryIcon(),
                PixelHeartIcon(),
                PixelKeycap(label: 'W A S D'),
                PixelAvatarWidget(avatarId: 'cat'),
                PixelAvatarWidget(avatarId: 'human'),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(PixelChefHatIcon), findsOneWidget);
      expect(find.byType(PixelMultiplayerIcon), findsOneWidget);
      expect(find.byType(PixelHomeIcon), findsOneWidget);
      expect(find.byType(PixelGroupIcon), findsOneWidget);
      expect(find.byType(PixelCoinIcon), findsOneWidget);
      expect(find.byType(PixelGearIcon), findsOneWidget);
      expect(find.byType(PixelBulbIcon), findsOneWidget);
      expect(find.byType(PixelKeycap), findsOneWidget);
      expect(find.text('W A S D'), findsOneWidget);
    });

    testWidgets('GameTopBar renders title, profile pill, and settings button',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameTopBar(
              title: 'CHAOS KITCHEN',
              subtitle: 'COOK • SERVE • TOGETHER',
              onBack: () {},
            ),
          ),
        ),
      );

      expect(find.text('CHAOS KITCHEN'), findsOneWidget);
      expect(find.text('COOK • SERVE • TOGETHER'), findsOneWidget);
      expect(find.byType(ProfilePill), findsOneWidget);
      expect(find.byType(SettingsButton), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    });
  });

  group('TitleScreen UI', () {
    testWidgets('renders brand, buttons, control hints, and district',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: TitleScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CHAOS KITCHEN'), findsOneWidget);
      expect(find.text('COOK • SERVE • TOGETHER'), findsOneWidget);
      expect(find.text('Good food is better together!'), findsOneWidget);
      expect(find.text('SOLO CAMPAIGN'), findsOneWidget);
      expect(find.text('START SHIFT'), findsOneWidget);
      expect(find.text('MULTIPLAYER'), findsOneWidget);
      expect(find.text('WORLD 1  |  KITCHEN DISTRICT'), findsOneWidget);

      // Keycaps
      expect(find.text('W A S D'), findsOneWidget);
      expect(find.text('MOVE'), findsOneWidget);
      expect(find.text('SPACE'), findsOneWidget);
      expect(find.text('USE'), findsOneWidget);
      expect(find.text('ESC'), findsOneWidget);
      expect(find.text('MENU'), findsOneWidget);

      // Top bar widgets
      expect(find.byType(ProfilePill), findsOneWidget);
      expect(find.byType(SettingsButton), findsOneWidget);
    });

    testWidgets('tapping SettingsButton opens SettingsDialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: TitleScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(SettingsButton));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsDialog), findsOneWidget);
      expect(find.text('SETTINGS'), findsOneWidget);
      expect(find.text('AUDIO & SOUND'), findsOneWidget);
      expect(find.text('BGM Music'), findsOneWidget);
      expect(find.text('Sound Effects (SFX)'), findsOneWidget);
      expect(find.text('CONTROLS CHEAT SHEET'), findsOneWidget);
    });

    testWidgets('tapping ProfilePill opens ProfileDialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: TitleScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ProfilePill));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileDialog), findsOneWidget);
      expect(find.text('CHEF PROFILE'), findsOneWidget);
      expect(find.text('Chef Cookie'), findsOneWidget);
      expect(find.text('SELECT CHEF MASCOT'), findsOneWidget);
      expect(find.text('CAREER STATS'), findsOneWidget);
    });
  });

  group('MultiplayerMenuScreen UI', () {
    testWidgets('renders party entry, choice cards, chip, and kitten speech bubble without sticker',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: MultiplayerMenuScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MULTIPLAYER'), findsOneWidget);
      expect(find.text('CO-OP KITCHEN'), findsOneWidget);
      expect(find.text('PARTY ENTRY'), findsOneWidget);
      expect(find.text('PLAY WITH FRIENDS'), findsOneWidget);
      expect(find.text('Up to 6 cooks in one kitchen, host included.'), findsOneWidget);
      expect(find.text('HOST GAME'), findsOneWidget);
      expect(find.text('JOIN GAME'), findsOneWidget);
      expect(find.text('How it works'), findsOneWidget);
      expect(find.text('COOK  •  SERVE  •  HAVE FUN  •  TOGETHER'), findsOneWidget);
      expect(find.text('Good food\nis better\ntogether!'), findsOneWidget);

      // Confirm raccoon sticker is completely removed
      expect(find.byKey(const ValueKey('multiplayer-sticker')), findsNothing);
    });

    testWidgets('tapping How it works chip opens HowItWorksDialog popover',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: MultiplayerMenuScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('How it works'));
      await tester.pumpAndSettle();

      expect(find.text('HOW IT WORKS'), findsOneWidget);
      expect(find.text('CONNECT SAME NETWORK'), findsOneWidget);
      expect(find.text('HOST OPENS ROOM'), findsOneWidget);
      expect(find.text('FRIENDS JOIN'), findsOneWidget);
      expect(find.text('COOK TOGETHER IN CHAOS!'), findsOneWidget);
      expect(find.text('GOT IT!'), findsOneWidget);

      await tester.tap(find.text('GOT IT!'));
      await tester.pumpAndSettle();
      expect(find.text('HOW IT WORKS'), findsNothing);
    });
  });
}
