import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../generated/shift_buttons.g.dart';

/// Interactive button using 9-slice pixel art textures from [ShiftButtons].
class PixelNineSliceButton extends StatefulWidget {
  const PixelNineSliceButton({
    super.key,
    required this.label,
    required this.states,
    required this.onPressed,
    this.leadingIcon,
    this.width = 140,
    this.height = 44,
    this.textColor,
    this.fontSize = 13.5,
    this.showFocusCorners = false,
    this.focusCornerColor = const Color(0xFFF9C74F),
  });

  final String label;
  final Map<String, PixelUiAsset> states;
  final VoidCallback? onPressed;
  final Widget? leadingIcon;
  final double width;
  final double height;
  final Color? textColor;
  final double fontSize;
  final bool showFocusCorners;
  final Color focusCornerColor;

  @override
  State<PixelNineSliceButton> createState() => _PixelNineSliceButtonState();
}

class _PixelNineSliceButtonState extends State<PixelNineSliceButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  PixelUiAsset get _asset {
    final state = !_enabled
        ? 'disabled'
        : _pressed
            ? 'pressed'
            : _hovered
                ? 'hover'
                : _focused
                    ? 'focused'
                    : 'default';
    return widget.states[state] ??
        widget.states['default'] ??
        ShiftButtons.btnSecondaryDefault;
  }

  void _activate() {
    if (_enabled) {
      widget.onPressed!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = _asset;
    final contentColor = widget.textColor ?? const Color(0xFF1E1724);

    final buttonCore = FocusableActionDetector(
      enabled: _enabled,
      mouseCursor:
          _enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
      },
      onShowHoverHighlight: (value) => setState(() => _hovered = value),
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTap: _enabled ? _activate : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: widget.width,
            minHeight: widget.height,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(asset.path),
                centerSlice: asset.centerSlice,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.none,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.leadingIcon != null) ...[
                        widget.leadingIcon!,
                        const SizedBox(width: 8),
                      ],
                      Text(
                        widget.label,
                        style: TextStyle(
                          color: contentColor,
                          fontFamily: 'monospace',
                          fontSize: widget.fontSize,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!widget.showFocusCorners) {
      return Semantics(
        button: true,
        enabled: _enabled,
        label: widget.label,
        child: buttonCore,
      );
    }

    // Wrap with floating pixel corner brackets
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: CustomPaint(
        painter: _FocusCornersPainter(color: widget.focusCornerColor),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: buttonCore,
        ),
      ),
    );
  }
}

class _FocusCornersPainter extends CustomPainter {
  const _FocusCornersPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    const arm = 6.0;

    // Top-Left ┌
    canvas.drawLine(const Offset(0, arm), const Offset(0, 0), paint);
    canvas.drawLine(const Offset(0, 0), const Offset(arm, 0), paint);

    // Top-Right ┐
    canvas.drawLine(
        Offset(size.width - arm, 0), Offset(size.width, 0), paint);
    canvas.drawLine(
        Offset(size.width, 0), Offset(size.width, arm), paint);

    // Bottom-Left └
    canvas.drawLine(
        Offset(0, size.height - arm), Offset(0, size.height), paint);
    canvas.drawLine(
        Offset(0, size.height), Offset(arm, size.height), paint);

    // Bottom-Right ┘
    canvas.drawLine(Offset(size.width - arm, size.height),
        Offset(size.width, size.height), paint);
    canvas.drawLine(Offset(size.width, size.height - arm),
        Offset(size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant _FocusCornersPainter oldDelegate) =>
      oldDelegate.color != color;
}
