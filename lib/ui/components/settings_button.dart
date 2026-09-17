import 'package:flutter/material.dart';

import '../dialogs/settings_dialog.dart';
import 'pixel_icons.dart';

/// Top-bar settings button with crisp gear icon.
/// Tapping it opens the [SettingsDialog].
class SettingsButton extends StatefulWidget {
  const SettingsButton({super.key});

  @override
  State<SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<SettingsButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          showDialog<void>(
            context: context,
            barrierColor: Colors.black.withValues(alpha: 0.75),
            builder: (_) => const SettingsDialog(),
          );
        },
        child: AnimatedScale(
          scale: _pressed ? 0.95 : (_hovered ? 1.05 : 1.0),
          duration: const Duration(milliseconds: 100),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 40,
            height: 40,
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
            child: const Center(
              child: PixelGearIcon(
                size: 20,
                color: Color(0xFFFFF1D0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
