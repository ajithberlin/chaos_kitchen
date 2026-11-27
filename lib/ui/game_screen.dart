import 'package:flutter/foundation.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/level/level_def.dart';
import 'hud.dart';
import '../game/systems/match_balance.dart';
import '../game/systems/profile_settings_service.dart';
import '../game/systems/progression_service.dart';
import 'results_screen.dart';
import 'touch_controls.dart';

/// Hosts the Flame [GameWidget] for one level attempt and routes to the
/// results screen when the game reports completion.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.level,
    required this.playerCount,
    this.difficulty,
  });

  final LevelDef level;
  final int playerCount;
  final GameDifficulty? difficulty;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final ChaosKitchenGame game;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    final profile = ProfileSettingsService.instance;
    game = ChaosKitchenGame(
      level: widget.level,
      playerCount: widget.playerCount,
      difficulty: widget.difficulty ?? profile.difficulty,
      localCharacterId: profile.avatar.id,
      onFinished: _onFinished,
    );
    // Edge-to-edge, chrome-free play area on phones and tablets.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _onFinished(GameResult result) async {
    if (_finished) return;
    _finished = true;
    try {
      await ProgressionService.instance.record(result);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Could not save progress. Your result is still shown.')));
      }
    }
    // We are inside the game loop; defer navigation to the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultsScreen(
            result: result,
            playerCount: widget.playerCount,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final showTouchControls = MediaQuery.sizeOf(context).shortestSide < 600 ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget<ChaosKitchenGame>(
            game: game,
            overlayBuilderMap: {
              'hud': (context, g) => KitchenHud(state: g.hud),
            },
            initialActiveOverlays: const ['hud'],
          ),
          if (showTouchControls) TouchControls(game: game),
        ],
      ),
    );
  }
}
