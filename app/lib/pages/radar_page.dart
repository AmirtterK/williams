import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/protocol.dart';
import '../core/settings.dart';
import '../services/drive_controller.dart';
import '../services/robot_link.dart';
import '../widgets/buttons.dart';
import '../widgets/edge_swap.dart';
import '../widgets/page_shell.dart';
import '../widgets/radar_view.dart';
import 'page_model.dart';

/// Radar tab: the last 360 degree scan, tap-to-turn and a turn calibration wizard.
class RadarPageModel extends PageModel {
  RadarPageModel({
    required this.drive,
    required this.link,
    required this.settings,
  });

  final DriveController drive;
  final RobotLink link;
  final AppSettings settings;

  /// Calibration wizard: 0 = off, 1 = ready to spin, 2 = "how far did it turn?"
  int calStep = 0;

  @override
  String get title => 'Radar';

  @override
  IconData get icon => LucideIcons.radar;

  bool get _manual => drive.mode == RobotMode.manual;

  @override
  EdgeLayout layout(BuildContext context) => EdgeLayout(
        key: 'radar-$calStep',
        centerKey: 'radar',
        leftWidth: 170,
        rightWidth: 210,
        left: _left,
        center: _center,
        right: _right,
      );

  // ---------------------------------------------------------------- actions

  void _turn(int deg) {
    if (!_manual) return;
    if (settings.haptics) HapticFeedback.selectionClick();
    drive.rotateBy(deg);
  }

  void _faceBest() {
    final s = link.scan;
    if (s == null) return;
    final a = s.bestAngle ?? s.bestIndex * s.stepDeg;
    _turn(a > 180 ? a - 360 : a);
  }

  void _setStep(int s) {
    calStep = s;
    notifyListeners();
  }

  void _spin() {
    if (!_manual) return;
    drive.rotateBy(360);
    _setStep(2);
  }

  void _adjust(double factor) {
    final cur = link.turnTenths ?? 80;
    link.setTurnCalibration((cur * factor).round());
    _setStep(1);
  }

  // ------------------------------------------------------------------ groups

  Widget _left(BuildContext c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      child: ListenableBuilder(
        listenable: link,
        builder: (context, _) {
          final s = link.scan;
          final lines = <String>[];
          if (s == null) {
            lines.add('No scan yet.');
          } else {
            final b = s.bestAngle ?? s.bestIndex * s.stepDeg;
            final bc = s.bestCm ?? s.cm[s.bestIndex];
            lines.add('Best way: $b° left, ${bc >= ScanResult.clearCm ? 'clear' : '$bc cm'}');
            final ago = DateTime.now().difference(s.at).inSeconds;
            lines.add('Scanned ${ago}s ago');
          }
          final t = link.turnTenths;
          lines.add(t == null ? 'Turn: unknown' : 'Turn: ${(t / 10).toStringAsFixed(1)} ms per degree');
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.cs.card,
              border: Border.all(color: context.cs.border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Radar', style: context.titleStyle),
                const SizedBox(height: 8),
                for (final l in lines) ...[
                  Text(l, style: context.mutedStyle),
                  const SizedBox(height: 4),
                ],
                const Spacer(),
                Text(
                  _manual ? 'Tap the radar to turn that way.' : 'Turning works in manual mode only.',
                  style: context.mutedStyle,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _center(BuildContext c) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: ListenableBuilder(
        listenable: link,
        builder: (context, _) => RadarView(
          scan: link.scan,
          scanning: link.scanRequested || link.telemetry.scanning,
          onTapAngle: _turn,
        ),
      ),
    );
  }

  Widget _stack(List<Widget> children, {Widget? header}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
      child: Column(
        children: [
          if (header != null) ...[header, const SizedBox(height: 8)],
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }

  Widget _right(BuildContext c) {
    if (calStep == 0) {
      return _stack([
        PanelButton(
          compact: true,
          icon: LucideIcons.radar,
          label: 'Scan 360°',
          enabled: _manual && link.connected,
          onTap: drive.scan,
        ),
        PanelButton(
          compact: true,
          icon: LucideIcons.rotateCcw,
          label: 'Left 90°',
          enabled: _manual,
          onTap: () => _turn(90),
        ),
        PanelButton(
          compact: true,
          icon: LucideIcons.rotateCw,
          label: 'Right 90°',
          enabled: _manual,
          onTap: () => _turn(-90),
        ),
        PanelButton(
          compact: true,
          icon: LucideIcons.navigation,
          label: 'Face best',
          enabled: _manual && link.scan != null,
          onTap: _faceBest,
        ),
        PanelButton(
          compact: true,
          icon: LucideIcons.ruler,
          label: 'Calibrate turn',
          enabled: _manual,
          onTap: () => _setStep(1),
        ),
      ]);
    }

    final head = Text(
      calStep == 1
          ? 'Put the tank on open floor. It will spin once.'
          : 'Did it come back exactly where it started?',
      style: c.mutedStyle,
    );
    if (calStep == 1) {
      return _stack([
        PanelButton(
          compact: true,
          icon: LucideIcons.rotateCw,
          label: 'Spin 360°',
          enabled: _manual,
          onTap: _spin,
        ),
        PanelButton(
          compact: true,
          icon: LucideIcons.check,
          label: 'Done',
          onTap: () => _setStep(0),
        ),
      ], header: head);
    }
    return _stack([
      PanelButton(
        compact: true,
        icon: LucideIcons.chevronsRight,
        label: 'Far too short',
        onTap: () => _adjust(1.15),
      ),
      PanelButton(
        compact: true,
        icon: LucideIcons.chevronRight,
        label: 'A bit short',
        onTap: () => _adjust(1.04),
      ),
      PanelButton(
        compact: true,
        icon: LucideIcons.check,
        label: 'About right',
        onTap: () => _setStep(0),
      ),
      PanelButton(
        compact: true,
        icon: LucideIcons.chevronLeft,
        label: 'A bit too far',
        onTap: () => _adjust(0.96),
      ),
      PanelButton(
        compact: true,
        icon: LucideIcons.chevronsLeft,
        label: 'Far too far',
        onTap: () => _adjust(0.85),
      ),
    ], header: head);
  }
}
