import 'package:flutter/material.dart';

import '../../net/net_config.dart';
import '../../net/protocol.dart';

/// Per-slot accent colours, matching the six seats of a room.
const List<Color> kSlotColors = <Color>[
  Color(0xFF42A5F5), // blue
  Color(0xFFEF5350), // red
  Color(0xFF66BB6A), // green
  Color(0xFFFFCA28), // amber
  Color(0xFFAB47BC), // purple
  Color(0xFF26C6DA), // cyan
];

Color colorForSlot(int slot) => kSlotColors[slot % kSlotColors.length];

/// The six-seat lobby grid. Empty seats render as dashed "OPEN" slots so the
/// room size is always obvious.
class PlayerSlotGrid extends StatelessWidget {
  const PlayerSlotGrid({
    super.key,
    required this.players,
    required this.localPlayerId,
    this.onToggleReady,
    this.compact = false,
  });

  final List<LobbyPlayer> players;
  final int localPlayerId;
  final void Function(bool ready)? onToggleReady;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        for (var slot = 0; slot < kMaxPlayers; slot++)
          _slot(context, slot),
      ],
    );
  }

  Widget _slot(BuildContext context, int slot) {
    final player = slot < players.length ? players[slot] : null;
    final width = compact ? 104.0 : 132.0;
    final height = compact ? 116.0 : 140.0;

    if (player == null) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF20203A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12, width: 2),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_circle_outline, color: Colors.white24, size: 30),
            SizedBox(height: 6),
            Text('OPEN',
                style: TextStyle(
                    color: Colors.white24,
                    fontSize: 12,
                    letterSpacing: 2)),
          ],
        ),
      );
    }

    final accent = colorForSlot(slot);
    final isLocal = player.id == localPlayerId;
    final canToggle = isLocal && !player.isHost && onToggleReady != null;

    return InkWell(
      onTap: canToggle ? () => onToggleReady!(!player.ready) : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF2C2C44),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isLocal ? Colors.white : accent.withValues(alpha: 0.55),
            width: isLocal ? 2.5 : 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: compact ? 20 : 24,
              backgroundColor: accent.withValues(alpha: 0.25),
              child: Icon(Icons.pets, color: accent, size: compact ? 22 : 26),
            ),
            const SizedBox(height: 8),
            Text(
              player.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              player.character.toUpperCase(),
              style: TextStyle(color: accent, fontSize: 10, letterSpacing: 1),
            ),
            const SizedBox(height: 6),
            if (player.isHost)
              const _Badge(label: 'HOST', color: Colors.orangeAccent)
            else if (player.ready)
              const _Badge(label: 'READY', color: Color(0xFF66BB6A))
            else
              const _Badge(label: 'NOT READY', color: Colors.white38),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1),
      ),
    );
  }
}

/// Card that tells guests where to connect (the Mini Militia "hotspot" step).
class HotspotHintCard extends StatelessWidget {
  const HotspotHintCard({super.key, required this.addresses, required this.port});

  final List<String> addresses;
  final int port;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF20203A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.wifi_tethering, color: Colors.orangeAccent, size: 20),
              SizedBox(width: 8),
              Text('OPEN A HOTSPOT',
                  style: TextStyle(
                      color: Colors.orangeAccent,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2)),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Turn on your phone\'s WiFi hotspot (or share the same WiFi), '
            'then have everyone tap JOIN ROOM. Players on the hotspot will '
            'find this room automatically.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 12),
          const Text('JOIN ADDRESS',
              style: TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 2)),
          const SizedBox(height: 4),
          if (addresses.isEmpty)
            const Text('No WiFi address detected — connect to a network first.',
                style: TextStyle(color: Colors.white54, fontSize: 13))
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final address in addresses)
                  SelectableText(
                    '$address:$port',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()]),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Small label + value row used in the lobby headers.
class LobbyStat extends StatelessWidget {
  const LobbyStat({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white38, fontSize: 10, letterSpacing: 2)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
