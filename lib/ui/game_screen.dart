import 'package:flutter/foundation.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/level/level_def.dart';
import '../game/registry/content_database.dart';
import 'hud.dart';
import 'level_select.dart';
import 'results_screen.dart';
import 'touch_controls.dart';

/// Hosts the Flame [GameWidget] for one level attempt and routes to the
/// results screen when the game reports completion.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.level,
    required this.playerCount,
  });

  final LevelDef level;
  final int playerCount;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final ChaosKitchenGame game;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    game = ChaosKitchenGame(
      level: widget.level,
      playerCount: widget.playerCount,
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

  void _onFinished(GameResult result) {
    if (_finished) return;
    _finished = true;
    Progress.record(
        widget.level, result.stars, ContentDatabase.instance!.levels.all);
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
