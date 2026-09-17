import 'package:flutter/material.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/registry/content_database.dart';
import 'game_screen.dart';

/// Post-level results: stars (GDD 5.3), score, retry / next level.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.result,
    required this.playerCount,
  });

  final GameResult result;
  final int playerCount;

  @override
  Widget build(BuildContext context) {
    final level = result.level;
    final thresholds = level.starThresholds;
    final levels = ContentDatabase.instance!.levels.all;
    final nextIndex = levels.indexWhere((l) => l.id == level.id) + 1;
    final hasNext = nextIndex > 0 && nextIndex < levels.length;

    return Scaffold(
      backgroundColor: const Color(0xFF1B1B2F),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              result.stars > 0 ? 'SHIFT COMPLETE!' : 'SHIFT OVER',
              style: const TextStyle(
                  color: Colors.orangeAccent,
                  fontSize: 36,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('${level.id} — ${level.name}',
                style: const TextStyle(color: Colors.white70, fontSize: 16)),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 0; s < 3; s++)
                  Icon(
                    s < result.stars ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 56,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Score: ${result.score}',
                style: const TextStyle(color: Colors.white, fontSize: 24)),
            const SizedBox(height: 8),
            Text(
              'Stars at ${thresholds[0]} / ${thresholds[1]} / ${thresholds[2]} pts',
              style: const TextStyle(color: Colors.white38, fontSize: 13),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _button(context, 'RETRY', () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => GameScreen(
                        level: level,
                        playerCount: playerCount,
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 16),
                if (hasNext)
                  _button(context, 'NEXT LEVEL', () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => GameScreen(
                          level: levels[nextIndex],
                          playerCount: playerCount,
                        ),
                      ),
                    );
                  }),
                const SizedBox(width: 16),
                _button(context, 'LEVEL SELECT', () {
                  Navigator.of(context).pop();
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(BuildContext context, String label, VoidCallback onTap) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.orangeAccent,
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}
