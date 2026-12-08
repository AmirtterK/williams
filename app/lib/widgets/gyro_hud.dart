import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/motion.dart';
import '../core/protocol.dart';
import '../core/settings.dart';
import '../services/drive_controller.dart';

Color _w(double a) => Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0).toDouble());

/// Live "gyroscope" display for the Drive screen.
///
///  * ring = full-speed tilt, inner circle = the dead zone
///  * dot  = where you are tilting (or the stick / pad), eased every frame so
///           it moves like a liquid; the values sent to the tank are NOT eased
///  * arcs = left and right track speed, filling smoothly
///  * the ring lights up while a finger holds the pad, and a light haptic tick
///    fires when you leave the dead zone
///
/// Plain canvas painting only (no blur layers), so it stays light on cheap phones.
class GyroHud extends StatefulWidget {
  const GyroHud({super.key, required this.drive});

  final DriveController drive;

  @override
  State<GyroHud> createState() => _GyroHudState();
}

class _GyroHudState extends State<GyroHud> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  Duration _last = Duration.zero;

  // smoothed display values
  double x = 0; // -1..1, right positive
  double y = 0; // -1..1, up positive
  double left = 0; // -1..1
  double right = 0;
  double act = 0; // 0..1, finger down
  double deadFrac = 0.17;
  final List<Offset> trail = [];
  bool _moving = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _last = t;
    final d = widget.drive;
    final s = d.settings;

    final tiltMode = d.mode == RobotMode.manual && s.input == InputMode.tilt;
    double tx = 0;
    double ty = 0;
    if (tiltMode) {
      if (d.active && d.tilt.hasData) {
        tx = -d.tilt.roll / s.tiltFullAngle;
        ty = -d.tilt.pitch / s.tiltFullAngle;
      }
    } else {
      tx = d.steer;
      ty = d.throttle;
    }
    final len = math.sqrt(tx * tx + ty * ty);
    if (len > 1) {
      tx /= len;
      ty /= len;
    }

    final k = s.reduceMotion ? 1.0 : 1 - math.exp(-Motion.hudEase * dt);
    x += (tx - x) * k;
    y += (ty - y) * k;
    left += (d.left / 100 - left) * k;
    right += (d.right / 100 - right) * k;
    act += ((d.active ? 1.0 : 0.0) - act) * (1 - math.exp(-10 * dt));
    deadFrac = s.tiltDeadZone / s.tiltFullAngle;

    trail.add(Offset(x, y));
    if (trail.length > Motion.trailLength) trail.removeAt(0);

    final moving = d.active && (d.throttle.abs() > 0.001 || d.steer.abs() > 0.001);
    if (moving && !_moving && s.haptics) HapticFeedback.lightImpact();
    _moving = moving;

    _frame.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _HudPainter(this, _frame),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _HudPainter extends CustomPainter {
  _HudPainter(this.s, Listenable repaint) : super(repaint: repaint);

  final _GyroHudState s;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.max(20.0, math.min(size.width, size.height) / 2 - 30);
    final act = s.act;

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // crosshair
    line
      ..strokeWidth = 1
      ..color = _w(0.10);
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), line);
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), line);

    // full-speed ring, brighter while a finger holds the pad
    line
      ..strokeWidth = 1.5 + act
      ..color = _w(0.25 + 0.55 * act);
    canvas.drawCircle(c, r, line);

    // dead zone
    line
      ..strokeWidth = 1
      ..color = _w(0.30);
    canvas.drawCircle(c, r * s.deadFrac, line);

    // 12 ticks around the ring
    line.strokeWidth = 1;
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final len = i % 3 == 0 ? 8.0 : 4.0;
      line.color = _w(i % 3 == 0 ? 0.45 : 0.22);
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * (r + 3),
        c + Offset(math.cos(a), math.sin(a)) * (r + 3 + len),
        line,
      );
    }

    // track speed arcs (left: bows left, right: bows right), forward = up
    const maxSweep = 50 * math.pi / 180;
    final arcRect = Rect.fromCircle(center: c, radius: r + 22);
    line
      ..strokeWidth = 4
      ..color = _w(0.12);
    canvas.drawArc(arcRect, math.pi - maxSweep, 2 * maxSweep, false, line);
    canvas.drawArc(arcRect, -maxSweep, 2 * maxSweep, false, line);
    line
      ..strokeWidth = 4
      ..color = _w(0.55 + 0.45 * act);
    canvas.drawArc(arcRect, math.pi, s.left * maxSweep, false, line);
    canvas.drawArc(arcRect, 0, -s.right * maxSweep, false, line);

    // dot trail
    final fill = Paint()..style = PaintingStyle.fill;
    final n = s.trail.length;
    for (var i = 0; i < n; i++) {
      final f = i / n;
      final p = s.trail[i];
      fill.color = _w(f * f * 0.35);
      canvas.drawCircle(
        c + Offset(p.dx * r, -p.dy * r),
        1.5 + f * 3.5,
        fill,
      );
    }

    // dot with a soft halo
    final dot = c + Offset(s.x * r, -s.y * r);
    fill.color = _w(0.10 + 0.12 * act);
    canvas.drawCircle(dot, 17, fill);
    fill.color = _w(0.95);
    canvas.drawCircle(dot, 6.5, fill);

    // centre mark
    fill.color = _w(0.5);
    canvas.drawCircle(c, 2, fill);
  }

  @override
  bool shouldRepaint(covariant _HudPainter old) => true;
}
