import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'level_select.dart';
import 'multiplayer/multiplayer_menu.dart';

/// Title screen: pick 1P or 2P, then move on to level select.
class TitleScreen extends StatelessWidget {
  const TitleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B1B2F),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'CHAOS KITCHEN',
              style: TextStyle(
                color: Colors.orangeAccent,
                fontSize: 52,
                fontWeight: FontWeight.w900,
                letterSpacing: 4,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Chop. Cook. Serve. Don\'t panic.',
              style: TextStyle(color: Colors.white54, fontSize: 16),
            ),
            const SizedBox(height: 48),
            _menuButton(context, '1 PLAYER', 1),
            const SizedBox(height: 16),
            _menuButton(context, '2 PLAYERS', 2),
            if (!kIsWeb) ...[
              const SizedBox(height: 16),
              _multiplayerButton(context),
            ],
            const SizedBox(height: 48),
            const Text(
              'P1: WASD move · Left Alt sprint · Space interact · Left Shift throw\n'
              'P2: Arrows move · Right Alt sprint · Right Ctrl interact · Right Shift throw',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _multiplayerButton(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 48,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.orangeAccent,
          side: const BorderSide(color: Colors.orangeAccent, width: 2),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const MultiplayerMenuScreen(),
            ),
          );
        },
        icon: const Icon(Icons.groups),
        label: const Text('MULTIPLAYER'),
      ),
    );
  }

  Widget _menuButton(BuildContext context, String label, int players) {
    return SizedBox(
      width: 240,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orangeAccent,
          foregroundColor: Colors.black,
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => LevelSelectScreen(playerCount: players),
            ),
          );
        },
        child: Text(label),
      ),
    );
  }
}
