import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/chaos_kitchen_game.dart';
import 'hud.dart';
import 'touch_controls.dart';

/// Shared fullscreen layout for local and LAN matches.
class MatchView extends StatelessWidget {
  const MatchView({super.key, required this.game, this.roomRole});

  final ChaosKitchenGame game;
  final String? roomRole;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: game.backgroundColor(),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screen = constraints.biggest;
          final usable = safe.deflateSize(screen);
          final showTouch = usable.shortestSide < 600 ||
              defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS;
          final controls = showTouch ? TouchControlLayout(usable) : null;
          final hudLayout = switch (controls?.sideRails) {
            true => KitchenHudLayout.inline,
            false => KitchenHudLayout.stacked,
            null => KitchenHudLayout.wide,
          };
          final clearance = controls?.clearance ?? EdgeInsets.zero;
          final playArea = Rect.fromLTRB(
            safe.left + clearance.left + 6,
            safe.top + hudLayout.height + 6,
            screen.width - safe.right - clearance.right - 6,
            screen.height - safe.bottom - clearance.bottom - 6,
          );
          game.setPlayArea(
            playArea,
            followChef: game.playerCount == 1 && (showTouch || kIsWeb),
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              GameWidget<ChaosKitchenGame>(game: game),
              KitchenHud(
                state: game.hud,
                layout: hudLayout,
                roomRole: roomRole,
                playArea: playArea,
              ),
              if (controls != null) TouchControls(game: game, layout: controls),
            ],
          );
        },
      ),
    );
  }
}
