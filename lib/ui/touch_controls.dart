import 'package:flame/components.dart' show Vector2;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/components/player.dart';
import 'pixel_ui.dart';
import 'virtual_joystick.dart';

/// Mobile controls for Player 1: an analog joystick on the left and a compact
/// cluster of action stickers on the right. Buttons stay pressed
/// while the finger is down so held interactions (chop / wash / extinguish)
/// keep working.
class TouchControls extends StatefulWidget {
  const TouchControls({super.key, required this.game});

  final ChaosKitchenGame game;

  @override
  State<TouchControls> createState() => _TouchControlsState();
}

class _TouchControlsState extends State<TouchControls> {
  final Set<LogicalKeyboardKey> _activeKeys = <LogicalKeyboardKey>{};
  final Map<int, LogicalKeyboardKey> _pointerKeys = <int, LogicalKeyboardKey>{};

  @override
  void dispose() {
    widget.game.clearTouchKeys();
    widget.game.clearJoystick();
    super.dispose();
  }

  void _press(int pointer, LogicalKeyboardKey key) {
    _pointerKeys[pointer] = key;
    if (_activeKeys.add(key)) {
      widget.game.setTouchKey(key, true);
      setState(() {});
    }
  }

  void _release(int pointer) {
    final key = _pointerKeys.remove(pointer);
    if (key == null || _pointerKeys.values.contains(key)) return;
    if (_activeKeys.remove(key)) {
      widget.game.setTouchKey(key, false);
      setState(() {});
    }
  }

  void _onJoystick(Offset direction) {
    widget.game.setJoystick(Vector2(direction.dx, direction.dy));
  }

  Widget _actionButton({
    required LogicalKeyboardKey key,
    required IconData icon,
    required String label,
    required String semanticLabel,
    double size = 56,
  }) {
    final active = _activeKeys.contains(key);
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: semanticLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => _press(event.pointer, key),
        onPointerUp: (event) => _release(event.pointer),
        onPointerCancel: (event) => _release(event.pointer),
        child: AnimatedScale(
          scale: active ? 0.92 : 1,
          duration: const Duration(milliseconds: 80),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 80),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: active
                      ? KitchenPalette.ember.withValues(alpha: 0.5)
                      : Colors.black.withValues(alpha: 0.45),
                  blurRadius: active ? 16 : 5,
                  spreadRadius: active ? 2 : 0,
                ),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PixelSticker(
                    source: PixelStickers.action, size: Size.square(size)),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: size * 0.28,
                      color: active ? KitchenPalette.ink : KitchenPalette.cream,
                      shadows: const [
                        Shadow(
                          color: KitchenPalette.ink,
                          offset: Offset(1, 1),
                        ),
                      ],
                    ),
                    Text(
                      label,
                      style: TextStyle(
                        color:
                            active ? KitchenPalette.ink : KitchenPalette.cream,
                        fontFamily: 'monospace',
                        fontSize: size >= 70 ? 10 : 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                        shadows: const [
                          Shadow(
                            color: KitchenPalette.ink,
                            offset: Offset(1, 1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const controls = ControlScheme.p1;
    return SafeArea(
      child: Stack(
        children: [
          Positioned(
            left: 14,
            bottom: 14,
            child: VirtualJoystick(onChanged: _onJoystick),
          ),
          Positioned(
            right: 18,
            bottom: 18,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _actionButton(
                  key: controls.sprintKey,
                  icon: Icons.speed,
                  label: 'DASH',
                  semanticLabel: 'Sprint',
                  size: 62,
                ),
                const SizedBox(width: 10),
                _actionButton(
                  key: controls.throwKey,
                  icon: Icons.front_hand,
                  label: 'THROW',
                  semanticLabel: 'Throw',
                  size: 70,
                ),
                const SizedBox(width: 10),
                _actionButton(
                  key: controls.interact,
                  icon: Icons.pan_tool_alt,
                  label: 'USE',
                  semanticLabel: 'Interact',
                  size: 78,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
