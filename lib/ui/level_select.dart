import 'package:flutter/material.dart';

import '../game/level/level_def.dart';
import 'game_screen.dart';

/// In-memory progression (stars per level + unlock count).
class Progress {
  static final Map<String, int> stars = {};
  static int unlocked = 1; // number of levels unlocked

  static void record(LevelDef level, int starCount, List<LevelDef> all) {
    final prev = stars[level.id] ?? 0;
    if (starCount > prev) stars[level.id] = starCount;
    final idx = all.indexWhere((l) => l.id == level.id);
    if (idx >= 0 && idx + 2 > unlocked) {
      unlocked = (idx + 2).clamp(1, all.length);
    }
  }
}

/// Level select for World 1 (1-1 .. 1-Boss).
class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  Widget build(BuildContext context) {
    const levels = Levels.world1;
    return Scaffold(
      backgroundColor: const Color(0xFF1B1B2F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('World 1 — ${playerCount}P'),
      ),
      body: Center(
        child: Wrap(
          spacing: 20,
          runSpacing: 20,
          children: [
            for (var i = 0; i < levels.length; i++)
              _levelTile(context, levels, i),
          ],
        ),
      ),
    );
  }

  Widget _levelTile(
      BuildContext context, List<LevelDef> levels, int index) {
    final level = levels[index];
    final locked = index >= Progress.unlocked;
    final starCount = Progress.stars[level.id] ?? 0;
    return Opacity(
      opacity: locked ? 0.35 : 1,
      child: InkWell(
        onTap: locked
            ? null
            : () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => GameScreen(
                      level: level,
                      playerCount: playerCount,
                    ),
                  ),
                );
              },
        child: Container(
          width: 150,
          height: 130,
          decoration: BoxDecoration(
            color: const Color(0xFF2C2C44),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: level.isBoss ? Colors.redAccent : Colors.white24,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(level.id,
                  style: const TextStyle(
                      color: Colors.orangeAccent,
                      fontSize: 22,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(level.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 0; s < 3; s++)
                    Icon(
                      s < starCount ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 20,
                    ),
                ],
              ),
              if (locked)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Icon(Icons.lock, color: Colors.white38, size: 16),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
