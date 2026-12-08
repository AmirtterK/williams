import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/settings.dart';
import '../core/tilt_curve.dart';
import '../services/drive_controller.dart';
import '../services/robot_link.dart';
import '../widgets/buttons.dart';
import '../widgets/edge_swap.dart';
import '../widgets/page_shell.dart';
import 'page_model.dart';

Color _w(double a) => Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0).toDouble());

/// Settings tab: tilt curve, speed, switches and the tank's turn calibration.
class SettingsPageModel extends PageModel {
  SettingsPageModel({
    required this.drive,
    required this.link,
    required this.settings,
    required this.onDisconnect,
  });

  final DriveController drive;
  final RobotLink link;
  final AppSettings settings;
  final VoidCallback onDisconnect;

  /// Changes when the tilt values are reset, so the sliders rebuild.
  int _resetN = 0;

  @override
  String get title => 'Settings';

  @override
  IconData get icon => LucideIcons.settings;

  @override
  EdgeLayout layout(BuildContext context) =>
      EdgeLayout(key: 'settings', centerKey: 'settings', center: _center);

  Widget _section(BuildContext c, String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.cs.card,
        border: Border.all(color: c.cs.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: c.titleStyle),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _slider(
    BuildContext c, {
    required String label,
    required String value,
    required double current,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(value, style: c.mutedStyle),
            ],
          ),
          const SizedBox(height: 6),
          ShadSlider(
            key: ValueKey('$label$_resetN'),
            initialValue: current,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          ShadSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _center(BuildContext c) {
    final s = settings;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(c, 'Tilt', [
            SizedBox(
              height: 90,
              child: CustomPaint(
                painter: _CurvePainter(
                  s.tiltDeadZone,
                  s.tiltFullAngle,
                  s.tiltCurve,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _slider(
              c,
              label: 'Dead zone',
              value: '${s.tiltDeadZone.toStringAsFixed(1)}°',
              current: s.tiltDeadZone,
              min: AppSettings.kMinDeadZone,
              max: AppSettings.kMaxDeadZone,
              divisions: 26,
              onChanged: (v) => s.update(() => s.tiltDeadZone = v),
            ),
            _slider(
              c,
              label: 'Full speed at',
              value: '${s.tiltFullAngle.toStringAsFixed(0)}°',
              current: s.tiltFullAngle,
              min: AppSettings.kMinFullAngle,
              max: AppSettings.kMaxFullAngle,
              divisions: 40,
              onChanged: (v) => s.update(() => s.tiltFullAngle = v),
            ),
            _slider(
              c,
              label: 'Curve',
              value: s.tiltCurve.toStringAsFixed(1),
              current: s.tiltCurve,
              min: AppSettings.kMinCurve,
              max: AppSettings.kMaxCurve,
              divisions: 20,
              onChanged: (v) => s.update(() => s.tiltCurve = v),
            ),
            SizedBox(
              height: 40,
              child: PanelButton(
                compact: true,
                icon: LucideIcons.rotateCcw,
                label: 'Reset tilt',
                onTap: () {
                  _resetN++;
                  s.resetTilt();
                },
              ),
            ),
          ]),
          _section(c, 'Driving', [
            _slider(
              c,
              label: 'Max speed',
              value: '${s.maxSpeed.toStringAsFixed(0)}%',
              current: s.maxSpeed,
              min: 20,
              max: 100,
              divisions: 16,
              onChanged: (v) => s.update(() => s.maxSpeed = v),
            ),
            _switch('Neutral pose on touch', s.autoNeutral,
                (v) => s.update(() => s.autoNeutral = v)),
            _switch('Invert throttle', s.invertThrottle,
                (v) => s.update(() => s.invertThrottle = v)),
            _switch('Invert steering', s.invertSteer,
                (v) => s.update(() => s.invertSteer = v)),
            _switch('Obstacle protection', s.protection,
                (v) => s.update(() => s.protection = v)),
          ]),
          _section(c, 'App', [
            _switch('Haptics', s.haptics, (v) => s.update(() => s.haptics = v)),
            _switch('Keep screen on', s.keepAwake,
                (v) => s.update(() => s.keepAwake = v)),
            _switch('Reduce motion', s.reduceMotion,
                (v) => s.update(() => s.reduceMotion = v)),
          ]),
          _section(c, 'Tank', [
            ListenableBuilder(
              listenable: link,
              builder: (context, _) {
                final t = link.turnTenths;
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        t == null
                            ? 'Turn calibration: not read yet'
                            : 'Turn calibration: ${(t / 10).toStringAsFixed(1)} ms per degree',
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      height: 40,
                      child: PanelButton(
                        compact: true,
                        icon: LucideIcons.minus,
                        label: '',
                        enabled: t != null,
                        onTap: () => link.setTurnCalibration((t ?? 80) - 2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 44,
                      height: 40,
                      child: PanelButton(
                        compact: true,
                        icon: LucideIcons.plus,
                        label: '',
                        enabled: t != null,
                        onTap: () => link.setTurnCalibration((t ?? 80) + 2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 44,
                      height: 40,
                      child: PanelButton(
                        compact: true,
                        icon: LucideIcons.refreshCw,
                        label: '',
                        onTap: () => link.send('?\n'),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: PanelButton(
                compact: true,
                icon: LucideIcons.power,
                label: 'Disconnect from ${link.deviceName}',
                onTap: onDisconnect,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Speed (up) against tilt angle (right): shows the dead zone and the curve.
class _CurvePainter extends CustomPainter {
  _CurvePainter(this.dead, this.full, this.curve);

  final double dead;
  final double full;
  final double curve;

  @override
  void paint(Canvas canvas, Size size) {
    const maxDeg = 60.0;
    double px(double deg) => deg / maxDeg * size.width;
    double py(double v) => size.height - v * (size.height - 4) - 2;

    final fill = Paint()..color = _w(0.07);
    canvas.drawRect(Rect.fromLTRB(0, 0, px(dead), size.height), fill);

    final axis = Paint()
      ..color = _w(0.2)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1), axis);
    canvas.drawLine(Offset(px(full), 0), Offset(px(full), size.height), axis);

    final path = Path()..moveTo(0, py(0));
    for (var d = 0.0; d <= maxDeg; d += 0.5) {
      final v = tiltCurve(d, deadZone: dead, fullAngle: full, curve: curve);
      path.lineTo(px(d), py(v));
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = _w(0.95),
    );
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) =>
      old.dead != dead || old.full != full || old.curve != curve;
}
