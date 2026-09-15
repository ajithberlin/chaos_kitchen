import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/chaos_kitchen_game.dart';
import '../game/components/player.dart';

/// Mobile controls for Player 1. Movement and interact buttons remain active
/// while the user's finger is down.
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

  Widget _button({
    required LogicalKeyboardKey key,
    required IconData icon,
    required String label,
    double size = 62,
  }) {
    final active = _activeKeys.contains(key);
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: label,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => _press(event.pointer, key),
        onPointerUp: (event) => _release(event.pointer),
        onPointerCancel: (event) => _release(event.pointer),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active ? const Color(0xFFFFA000) : const Color(0xDD263238),
            border: Border.all(
              color: active ? Colors.white : const Color(0xFFFFB300),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 5,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: size * 0.48,
            color: active ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required LogicalKeyboardKey key,
    required String label,
    required String semanticLabel,
    required IconData icon,
    required double width,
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          width: width,
          height: 62,
          decoration: BoxDecoration(
            color: active ? const Color(0xFFFFA000) : const Color(0xDD263238),
            border: Border.all(
              color: active ? Colors.white : const Color(0xFFFFB300),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 5,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 23,
                color: active ? Colors.black : Colors.white,
              ),
              Text(
                label,
                style: TextStyle(
                  color: active ? Colors.black : Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const controls = ControlScheme.p1;
    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned(
            left: 16,
            bottom: 14,
            child: SizedBox(
              width: 190,
              height: 190,
              child: Stack(
                children: [
                  Positioned(
                    left: 64,
                    top: 0,
                    child: _button(
                      key: controls.up,
                      icon: Icons.keyboard_arrow_up,
                      label: 'Move up',
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 64,
                    child: _button(
                      key: controls.left,
                      icon: Icons.keyboard_arrow_left,
                      label: 'Move left',
                    ),
                  ),
                  Positioned(
                    left: 128,
                    top: 64,
                    child: _button(
                      key: controls.right,
                      icon: Icons.keyboard_arrow_right,
                      label: 'Move right',
                    ),
                  ),
                  Positioned(
                    left: 64,
                    top: 128,
                    child: _button(
                      key: controls.down,
                      icon: Icons.keyboard_arrow_down,
                      label: 'Move down',
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 20,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _actionButton(
                  key: controls.interact,
                  label: 'USE',
                  semanticLabel: 'Interact',
                  icon: Icons.pan_tool_alt,
                  width: 86,
                ),
                const SizedBox(width: 10),
                _actionButton(
                  key: controls.sprintKey,
                  label: 'DASH',
                  semanticLabel: 'Sprint',
                  icon: Icons.speed,
                  width: 72,
                ),
                const SizedBox(width: 10),
                _actionButton(
                  key: controls.throwKey,
                  label: 'THROW',
                  semanticLabel: 'Throw',
                  icon: Icons.front_hand,
                  width: 86,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
