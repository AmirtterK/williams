import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/protocol.dart';

Color _w(double a) => Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0).toDouble());

/// Top-down plot of the last 360 degree scan. Straight ahead is up, angles to
/// the left are counter-clockwise. Tap anywhere to get the bearing (degrees,
/// + = left) so the tank can turn that way.
class RadarView extends StatefulWidget {
  const RadarView({
    super.key,
    required this.scan,
    required this.scanning,
    required this.onTapAngle,
  });

  final ScanResult? scan;
  final bool scanning;
  final ValueChanged<int> onTapAngle;

  @override
  State<RadarView> createState() => _RadarViewState();
}

class _RadarViewState extends State<RadarView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _t = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final v = d.localPosition - size.center(Offset.zero);
            if (v.distance < 12) return;
            // up = 0, left = +90
            var deg = math.atan2(-v.dx, -v.dy) * 180 / math.pi;
            if (deg > 180) deg -= 360;
            widget.onTapAngle(deg.round());
          },
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _RadarPainter(widget.scan, widget.scanning, _t),
              child: const SizedBox.expand(),
            ),
          ),
        );
      },
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.scan, this.scanning, Listenable repaint)
      : _t = repaint as ValueNotifier<double>,
        super(repaint: repaint);

  final ScanResult? scan;
  final bool scanning;
  final ValueNotifier<double> _t;

  Offset _pt(Offset c, double r, double degLeft) {
    final a = degLeft * math.pi / 180;
    return c + Offset(-math.sin(a) * r, -math.cos(a) * r);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.max(20.0, math.min(size.width, size.height) / 2 - 14);

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // range rings: 50, 100, 150, 200 cm
    for (var i = 1; i <= 4; i++) {
      line.color = _w(i == 4 ? 0.35 : 0.12);
      canvas.drawCircle(c, r * i / 4, line);
    }
    // spokes every 30 degrees
    line.color = _w(0.10);
    for (var d = 0; d < 360; d += 30) {
      canvas.drawLine(c, _pt(c, r, d.toDouble()), line);
    }
    // "ahead" marker
    line
      ..strokeWidth = 2
      ..color = _w(0.8);
    canvas.drawLine(_pt(c, r + 2, 0), _pt(c, r - 8, 0), line);

    final s = scan;
    if (s != null && s.count > 2) {
      final path = Path();
      for (var i = 0; i < s.count; i++) {
        final p = _pt(c, r * s.cm[i] / ScanResult.clearCm, (i * s.stepDeg).toDouble());
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = _w(0.10),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round
          ..color = _w(0.85),
      );
      final dotP = Paint()..color = _w(0.9);
      for (var i = 0; i < s.count; i++) {
        canvas.drawCircle(
          _pt(c, r * s.cm[i] / ScanResult.clearCm, (i * s.stepDeg).toDouble()),
          2.2,
          dotP,
        );
      }
      // most open direction
      final b = s.bestIndex;
      final bp = _pt(c, r * s.cm[b] / ScanResult.clearCm, (b * s.stepDeg).toDouble());
      line
        ..strokeWidth = 2.5
        ..color = _w(1);
      canvas.drawLine(c, bp, line);
      canvas.drawCircle(bp, 6, Paint()..color = _w(1));
      canvas.drawCircle(
        bp,
        11,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = _w(0.6),
      );
    }

    // sweep while the tank is spinning
    if (scanning) {
      final base = (_t.value * 360 / 2.2) % 360;
      for (var i = 0; i < 14; i++) {
        line
          ..strokeWidth = 2
          ..color = _w(0.6 * (1 - i / 14));
        canvas.drawLine(c, _pt(c, r, base - i * 2.2), line);
      }
    }

    // the tank
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: 14, height: 20),
      const Radius.circular(3),
    );
    canvas.drawRRect(body, Paint()..color = _w(1));
    canvas.drawLine(
      c,
      c + const Offset(0, -17),
      Paint()
        ..color = _w(1)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => true;
}
