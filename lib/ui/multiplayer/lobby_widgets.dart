import 'package:flutter/material.dart';

import '../../net/net_config.dart';
import '../../net/protocol.dart';
import '../pixel_ui.dart';
import '../components/pixel_icons.dart';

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
        for (var slot = 0; slot < kMaxPlayers; slot++) _slot(context, slot),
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
          color: KitchenPalette.inkSoft.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(12),
          border:
              Border.all(color: KitchenPalette.smoke.withValues(alpha: 0.3)),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_circle_outline, color: Color(0x66FFFFFF), size: 30),
            SizedBox(height: 6),
            Text('OPEN',
                style: TextStyle(
                    color: Color(0x88FFFFFF),
                    fontFamily: 'monospace',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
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
          color: KitchenPalette.inkRaised.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                isLocal ? KitchenPalette.cream : accent.withValues(alpha: 0.6),
            width: isLocal ? 2.5 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              offset: const Offset(0, 3),
              blurRadius: 5,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: compact ? 20 : 24,
              backgroundColor: accent.withValues(alpha: 0.22),
              child: PixelAvatarWidget(
                  avatarId: player.character, size: compact ? 40 : 48),
            ),
            const SizedBox(height: 8),
            Text(
              player.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: KitchenPalette.cream,
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              player.character.toUpperCase(),
              style: TextStyle(
                  color: accent,
                  fontFamily: 'monospace',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1),
            ),
            const SizedBox(height: 6),
            if (player.isHost)
              const _Badge(label: 'HOST', color: KitchenPalette.butter)
            else if (player.ready)
              const _Badge(label: 'READY', color: KitchenPalette.mint)
            else
              const _Badge(label: 'NOT READY', color: KitchenPalette.smoke),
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
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color,
            fontFamily: 'monospace',
            fontSize: 8.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 1),
      ),
    );
  }
}

/// Card that tells guests where to connect (the Mini Militia "hotspot" step).
class HotspotHintCard extends StatelessWidget {
  const HotspotHintCard(
      {super.key, required this.addresses, required this.port});

  final List<String> addresses;
  final int port;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KitchenPalette.inkSoft.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: KitchenPalette.ember.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.wifi_tethering,
                  color: KitchenPalette.butter, size: 20),
              SizedBox(width: 8),
              Text('OPEN A HOTSPOT',
                  style: TextStyle(
                      color: KitchenPalette.butter,
                      fontFamily: 'monospace',
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2)),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Turn on your phone\'s WiFi hotspot (or share the same WiFi), '
            'then have everyone tap JOIN ROOM. Players on the hotspot will '
            'find this room automatically.',
            style: TextStyle(
                color: KitchenPalette.smoke,
                fontFamily: 'monospace',
                fontSize: 11.5,
                height: 1.45),
          ),
          const SizedBox(height: 12),
          const Text('JOIN ADDRESS',
              style: TextStyle(
                  color: KitchenPalette.smoke,
                  fontFamily: 'monospace',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2)),
          const SizedBox(height: 4),
          if (addresses.isEmpty)
            const Text('No WiFi address detected — connect to a network first.',
                style: TextStyle(
                    color: KitchenPalette.smoke,
                    fontFamily: 'monospace',
                    fontSize: 12))
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final address in addresses)
                  SelectableText(
                    '$address:$port',
                    style: const TextStyle(
                        color: KitchenPalette.cream,
                        fontFamily: 'monospace',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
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
                color: KitchenPalette.smoke,
                fontFamily: 'monospace',
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 2)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: KitchenPalette.cream,
                fontFamily: 'monospace',
                fontSize: 15,
                fontWeight: FontWeight.w900)),
      ],
    );
  }
}
