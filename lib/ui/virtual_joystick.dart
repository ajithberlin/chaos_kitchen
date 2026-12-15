import 'package:flutter/material.dart';

/// A lightweight analog thumb-stick used by the mobile touch overlay.
///
/// Reports a direction vector whose magnitude is 0..1 (already dead-zoned) and
/// recentres itself on release. It is intentionally translucent and compact so
/// the full-screen game stays readable underneath, like most mobile titles.
class VirtualJoystick extends StatefulWidget {
  const VirtualJoystick({
    super.key,
    required this.onChanged,
    this.radius = 58,
    this.knobRadius = 26,
    this.deadZone = 0.16,
    this.semanticLabel = 'Move',
  });

  /// Called with the current direction (magnitude 0..1) whenever it changes.
  final ValueChanged<Offset> onChanged;

  /// Radius of the static base.
  final double radius;

  /// Radius of the draggable knob.
  final double knobRadius;

  /// Magnitude below which the stick reports neutral.
  final double deadZone;

  final String semanticLabel;

  @override
  State<VirtualJoystick> createState() => _VirtualJoystickState();
}

class _VirtualJoystickState extends State<VirtualJoystick> {
  int? _pointer;
  Offset _knob = Offset.zero;
  bool _active = false;

  double get _maxTravel => widget.radius - widget.knobRadius * 0.35;

  void _updateFromLocal(Offset local) {
    final center = Offset(widget.radius, widget.radius);
    var delta = local - center;
    final distance = delta.distance;
    final maxTravel = _maxTravel;
    if (distance > maxTravel && distance > 0) {
      delta = delta / distance * maxTravel;
    }
    final normalized = delta / maxTravel;
    final value =
        normalized.distance < widget.deadZone ? Offset.zero : normalized;
    setState(() {
      _knob = delta;
      _active = true;
    });
    widget.onChanged(value);
  }

  void _reset() {
    _pointer = null;
    if (!_active && _knob == Offset.zero) return;
    setState(() {
      _knob = Offset.zero;
      _active = false;
    });
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.radius * 2;
    return Semantics(
      label: widget.semanticLabel,
      container: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (_pointer != null) return;
          _pointer = event.pointer;
          _updateFromLocal(event.localPosition);
        },
        onPointerMove: (event) {
          if (_pointer != event.pointer) return;
          _updateFromLocal(event.localPosition);
        },
        onPointerUp: (event) {
          if (_pointer != event.pointer) return;
          _reset();
        },
        onPointerCancel: (event) {
          if (_pointer != event.pointer) return;
          _reset();
        },
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _JoystickPainter(
              knob: _knob,
              radius: widget.radius,
              knobRadius: widget.knobRadius,
              active: _active,
            ),
          ),
        ),
      ),
    );
  }
}

class _JoystickPainter extends CustomPainter {
  _JoystickPainter({
    required this.knob,
    required this.radius,
    required this.knobRadius,
    required this.active,
  });

  final Offset knob;
  final double radius;
  final double knobRadius;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(radius, radius);
    canvas.drawCircle(center, radius, Paint()..color = const Color(0x77122637));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = active ? const Color(0xeeffcf58) : const Color(0x99ffcf58),
    );

    final knobCenter = center + knob;
    canvas.drawCircle(
      knobCenter,
      knobRadius,
      Paint()
        ..color = active ? const Color(0xdd39ebbd) : const Color(0xaa18856a),
    );
    canvas.drawCircle(
      knobCenter,
      knobRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xbbfff8bd),
    );
  }

  @override
  bool shouldRepaint(_JoystickPainter oldDelegate) =>
      oldDelegate.knob != knob ||
      oldDelegate.active != active ||
      oldDelegate.radius != radius;
}
