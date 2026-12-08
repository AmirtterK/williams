import 'dart:math' as math;

import 'package:flutter/widgets.dart';

Color _w(double a) => Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0).toDouble());

/// On-screen joystick. [onChanged] gets throttle (up = +1), steer (right = +1)
/// and whether a finger is down. Letting go snaps the knob back to the centre.
class Joystick extends StatefulWidget {
  const Joystick({super.key, required this.onChanged});

  final void Function(double throttle, double steer, bool down) onChanged;

  @override
  State<Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<Joystick> {
  Offset _knob = Offset.zero; // -1..1 each, screen coordinates (y down)
  bool _down = false;
  int? _pointer;

  void _update(Offset local, Size size) {
    final r = math.min(size.width, size.height) / 2;
    var v = (local - size.center(Offset.zero)) / r;
    final len = v.distance;
    if (len > 1) v = v / len;
    setState(() => _knob = v);
    widget.onChanged(-v.dy, v.dx, true);
  }

  void _end() {
    setState(() {
      _knob = Offset.zero;
      _down = false;
      _pointer = null;
    });
    widget.onChanged(0, 0, false);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (_pointer != null) return;
            _pointer = e.pointer;
            _down = true;
            _update(e.localPosition, size);
          },
          onPointerMove: (e) {
            if (e.pointer == _pointer) _update(e.localPosition, size);
          },
          onPointerUp: (e) {
            if (e.pointer == _pointer) _end();
          },
          onPointerCancel: (e) {
            if (e.pointer == _pointer) _end();
          },
          child: CustomPaint(
            painter: _StickPainter(_knob, _down),
            child: const SizedBox.expand(),
          ),
        );
      },
    );
  }
}

class _StickPainter extends CustomPainter {
  _StickPainter(this.knob, this.down);

  final Offset knob;
  final bool down;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 4;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = _w(down ? 0.8 : 0.3);
    canvas.drawCircle(c, r, line);
    line
      ..strokeWidth = 1
      ..color = _w(0.12);
    canvas.drawCircle(c, r * 0.5, line);
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), line);
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), line);
    final fill = Paint()..style = PaintingStyle.fill;
    final k = c + knob * (r - 22);
    fill.color = _w(down ? 0.18 : 0.08);
    canvas.drawCircle(k, 34, fill);
    fill.color = _w(down ? 1 : 0.7);
    canvas.drawCircle(k, 20, fill);
  }

  @override
  bool shouldRepaint(covariant _StickPainter old) =>
      old.knob != knob || old.down != down;
}
