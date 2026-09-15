import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/level/level_def.dart';
import '../net/network_bridge.dart';
import 'hud.dart';
import 'results_screen.dart';
import 'touch_controls.dart';

/// Hosts a networked match: the Flame game renders the shared kitchen while
/// the [NetworkBridge] moves input up and snapshots down.
class NetworkedGameScreen extends StatefulWidget {
  const NetworkedGameScreen({
    super.key,
    required this.level,
    required this.bridge,
  });

  final LevelDef level;
  final NetworkBridge bridge;

  @override
  State<NetworkedGameScreen> createState() => _NetworkedGameScreenState();
}

class _NetworkedGameScreenState extends State<NetworkedGameScreen> {
  late final ChaosKitchenGame game;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    game = ChaosKitchenGame(
      level: widget.level,
      playerCount: widget.bridge.playerCount,
      onFinished: widget.bridge.isHost ? _onHostFinished : _ignoreResult,
      network: widget.bridge,
      roster: widget.bridge.roster,
      localPlayerId: widget.bridge.localPlayerId,
    );
    widget.bridge.finishSignal?.addListener(_onRemoteFinish);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    widget.bridge.finishSignal?.removeListener(_onRemoteFinish);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _ignoreResult(GameResult result) {}

  void _onHostFinished(GameResult result) {
    if (_navigated) return;
    _navigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultsScreen(
            result: result,
            playerCount: widget.bridge.playerCount,
          ),
        ),
      );
    });
  }

  void _onRemoteFinish() {
    if (_navigated) return;
    final finish = widget.bridge.finishSignal?.value;
    if (finish == null) return;
    _navigated = true;
    final result = GameResult(
      level: widget.level,
      score: finish.score,
      stars: finish.stars,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultsScreen(
            result: result,
            playerCount: widget.bridge.playerCount,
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
          Positioned(
            top: 8,
            left: 12,
            child: _RoleChip(isHost: widget.bridge.isHost),
          ),
        ],
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.isHost});

  final bool isHost;

  @override
  Widget build(BuildContext context) {
    final color = isHost ? Colors.orangeAccent : const Color(0xFF42A5F5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isHost ? Icons.wifi_tethering : Icons.phone_android,
              color: color, size: 14),
          const SizedBox(width: 6),
          Text(
            isHost ? 'HOST' : 'GUEST',
            style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5),
          ),
        ],
      ),
    );
  }
}
