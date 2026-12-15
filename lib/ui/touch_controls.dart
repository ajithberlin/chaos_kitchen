import 'package:flame/components.dart' show Vector2;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/components/player.dart';
import 'pixel_ui.dart';
import 'virtual_joystick.dart';

/// Touch targets and the space the camera leaves for them, inside the safe area.
class TouchControlLayout {
  factory TouchControlLayout(Size size) {
    final sideRails = size.width > size.height && size.width >= 480;
    final scale =
        (sideRails ? size.height / 390 : size.width / 400).clamp(.72, 1.0);
    return TouchControlLayout._(
      sideRails: sideRails,
      joystick: sideRails
          ? (size.height * .26).clamp(84, 100).toDouble()
          : (size.width * .28).clamp(72, 108).toDouble(),
      dash: (48 * scale).clamp(44, 48).toDouble(),
      toss: (52 * scale).clamp(44, 52).toDouble(),
      use: (60 * scale).clamp(44, 60).toDouble(),
      inset: size.width < 300 ? 6 : 10,
      gap: size.width < 300 ? 4 : 8,
    );
  }

  const TouchControlLayout._({
    required this.sideRails,
    required this.joystick,
    required this.dash,
    required this.toss,
    required this.use,
    required this.inset,
    required this.gap,
  });

  final bool sideRails;
  final double joystick;
  final double dash;
  final double toss;
  final double use;
  final double inset;
  final double gap;

  EdgeInsets get clearance => sideRails
      ? EdgeInsets.only(left: joystick + inset, right: use + inset)
      : EdgeInsets.only(bottom: joystick + inset);
}

/// Mobile controls for Player 1: an analog joystick on the left and a compact
/// cluster of action stickers on the right. Buttons stay pressed
/// while the finger is down so held interactions (chop / wash / extinguish)
/// keep working.
class TouchControls extends StatefulWidget {
  const TouchControls({super.key, required this.game, this.layout});

  final ChaosKitchenGame game;
  final TouchControlLayout? layout;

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
                    source: PixelStickers.action,
                    size: Size.square(size),
                    active: active),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout =
              widget.layout ?? TouchControlLayout(constraints.biggest);
          final actions = [
            _actionButton(
              key: controls.sprintKey,
              icon: Icons.speed,
              label: 'DASH',
              semanticLabel: 'Sprint',
              size: layout.dash,
            ),
            _actionButton(
              key: controls.throwKey,
              icon: Icons.front_hand,
              label: 'THROW',
              semanticLabel: 'Throw',
              size: layout.toss,
            ),
            _actionButton(
              key: controls.interact,
              icon: Icons.pan_tool_alt,
              label: 'USE',
              semanticLabel: 'Interact',
              size: layout.use,
            ),
          ];
          return Stack(
            children: [
              Positioned(
                left: layout.inset,
                bottom: layout.inset,
                child: VirtualJoystick(
                  onChanged: _onJoystick,
                  radius: layout.joystick / 2,
                  knobRadius: layout.joystick * .23,
                ),
              ),
              Positioned(
                right: layout.inset,
                bottom: layout.inset,
                child: Flex(
                  direction: layout.sideRails ? Axis.vertical : Axis.horizontal,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  spacing: layout.gap,
                  children: actions,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
