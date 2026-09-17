import 'package:flutter/material.dart';

import '../../game/systems/profile_settings_service.dart';
import '../dialogs/profile_dialog.dart';
import 'pixel_icons.dart';

/// Top-bar pill badge displaying the player's avatar, level, and gold coins.
/// Tapping it opens the [ProfileDialog].
class ProfilePill extends StatefulWidget {
  const ProfilePill({super.key});

  @override
  State<ProfilePill> createState() => _ProfilePillState();
}

class _ProfilePillState extends State<ProfilePill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ProfileSettingsService.instance,
      builder: (context, _) {
        final profile = ProfileSettingsService.instance;

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: () {
              showDialog<void>(
                context: context,
                barrierColor: Colors.black.withValues(alpha: 0.75),
                builder: (_) => const ProfileDialog(),
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1E30).withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _hovered
                      ? const Color(0xFF6374A6)
                      : const Color(0xFF38415F),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    offset: const Offset(0, 3),
                    blurRadius: 4,
                  ),
                  if (_hovered)
                    BoxShadow(
                      color: const Color(0xFF4C5D8C).withValues(alpha: 0.35),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PixelAvatarWidget(
                    avatarId: profile.avatar.id,
                    size: 26,
                    showBorder: false,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Lv. ${profile.level}',
                    style: const TextStyle(
                      color: Color(0xFFFFF1D0),
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const PixelCoinIcon(size: 18),
                  const SizedBox(width: 6),
                  Text(
                    '${profile.coins}',
                    style: const TextStyle(
                      color: Color(0xFFFFF1D0),
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
