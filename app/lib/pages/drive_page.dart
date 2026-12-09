import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/protocol.dart';
import '../core/settings.dart';
import '../services/drive_controller.dart';
import '../services/robot_link.dart';
import '../widgets/buttons.dart';
import '../widgets/edge_swap.dart';
import '../widgets/gyro_hud.dart';
import '../widgets/joystick.dart';
import '../widgets/page_shell.dart';
import 'page_model.dart';

/// Drive tab: Manual (tilt / pad / stick), Auto and RL.
///
/// The centre (mode switch, gyro HUD, horn / beeps / scan row) never moves.
/// The groups on the two sides change with the mode and the input type, and
/// slide to the screen edges when you switch.
class DrivePageModel extends PageModel {
  DrivePageModel({
    required this.drive,
    required this.link,
    required this.settings,
  }) {
    _lastMode = drive.mode;
    drive.addListener(_watch);
  }

  final DriveController drive;
  final RobotLink link;
  final AppSettings settings;

  late RobotMode _lastMode;
  bool beepsOpen = false;

  @override
  String get title => 'Drive';

  @override
  IconData get icon => LucideIcons.gamepad2;

  /// The tank can fall back to manual by itself: follow it.
  void _watch() {
    if (drive.mode != _lastMode) {
      _lastMode = drive.mode;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    drive.removeListener(_watch);
    super.dispose();
  }

  @override
  EdgeLayout layout(BuildContext context) {
    final m = drive.mode;
    final input = settings.input;
    final manual = m == RobotMode.manual;
    return EdgeLayout(
      key: 'drive-${m.name}-${manual ? input.name : '-'}',
      centerKey: 'drive',
      leftWidth: 150,
      rightWidth: manual && input == InputMode.joystick ? 230 : 200,
      left: (c) => _left(c, m, input),
      center: _center,
      right: (c) => _right(c, m, input),
    );
  }

  // ------------------------------------------------------------- side groups

  Widget _panel(List<Widget> children, {required bool leftSide}) {
    return Padding(
      padding: EdgeInsets.fromLTRB(leftSide ? 10 : 6, 8, leftSide ? 6 : 10, 8),
      child: ButtonStack(children: children),
    );
  }

  Widget _dirBtn(DriveDir d, IconData icon, String label) => HoldButton(
        icon: icon,
        label: label,
        onChanged: (down) => drive.holdDir(d, down),
      );

  Widget _left(BuildContext c, RobotMode m, InputMode input) {
    final manual = m == RobotMode.manual;
    if (manual && input == InputMode.buttons) {
      return _panel([
        _dirBtn(DriveDir.forward, LucideIcons.arrowUp, 'Forward'),
        _dirBtn(DriveDir.back, LucideIcons.arrowDown, 'Back'),
      ], leftSide: true);
    }
    return _panel([
      if (manual && input == InputMode.tilt)
        PanelButton(
          icon: LucideIcons.crosshair,
          label: 'Neutral',
          onTap: drive.calibrate,
        ),
      PanelButton(
        icon: LucideIcons.square,
        label: manual ? 'Stop' : 'Stop auto',
        fireOnDown: true, // acts the moment you touch it, not when you lift
        onTap: drive.stopAll,
      ),
    ], leftSide: true);
  }

  Widget _right(BuildContext c, RobotMode m, InputMode input) {
    if (m == RobotMode.manual) {
      switch (input) {
        case InputMode.tilt:
          return _panel([
            HoldButton(
              icon: LucideIcons.hand,
              label: 'HOLD TO DRIVE\ntilt the phone',
              onChanged: (down) => down ? drive.press() : drive.release(),
            ),
          ], leftSide: false);
        case InputMode.buttons:
          return _panel([
            _dirBtn(DriveDir.left, LucideIcons.arrowLeft, 'Left'),
            _dirBtn(DriveDir.right, LucideIcons.arrowRight, 'Right'),
          ], leftSide: false);
        case InputMode.joystick:
          return Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
            child: Joystick(
              onChanged: (t, s, down) => drive.setManual(t, s, down: down),
            ),
          );
      }
    }
    final auto = m == RobotMode.auto;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
      child: ListenableBuilder(
        listenable: link,
        builder: (context, _) {
          final scan = link.scan;
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.cs.card,
              border: Border.all(color: context.cs.border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: FillScroll(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(auto ? 'Auto mode' : 'RL mode', style: context.titleStyle),
                  const SizedBox(height: 8),
                  Text(
                    auto
                        ? 'The tank drives itself. When blocked it spins 360° and takes the most open way.'
                        : 'An outside policy sends the drive commands. The phone only keeps the link alive.',
                    style: context.mutedStyle,
                  ),
                  const Spacer(),
                  if (auto && scan != null && scan.bestAngle != null)
                    Text(
                      'Last best way: ${scan.bestAngle}° left, ${scan.bestCm} cm',
                      style: context.mutedStyle,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------------ centre

  void _setMode(RobotMode m) {
    if (m == drive.mode) return;
    drive.setMode(m);
    notifyListeners();
  }

  Widget _center(BuildContext c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Column(
        children: [
          // scrolls sideways on a narrow screen instead of overflowing
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: box.maxWidth),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Seg<RobotMode>(
                      value: drive.mode,
                      items: const [
                        (RobotMode.manual, 'Manual'),
                        (RobotMode.auto, 'Auto'),
                        (RobotMode.rl, 'RL'),
                      ],
                      onChanged: _setMode,
                    ),
                    if (drive.mode == RobotMode.manual) ...[
                      const SizedBox(width: 10),
                      Seg<InputMode>(
                        value: settings.input,
                        items: const [
                          (InputMode.tilt, 'Tilt'),
                          (InputMode.buttons, 'Pad'),
                          (InputMode.joystick, 'Stick'),
                        ],
                        onChanged: (v) => settings.update(() => settings.input = v),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: _hud(c)),
          _bottom(c),
        ],
      ),
    );
  }

  String _status() {
    final t = link.telemetry;
    final parts = <String>[];
    if (drive.mode == RobotMode.auto) {
      parts.add(t.scanning ? 'Scanning…' : 'Driving itself');
    } else if (drive.mode == RobotMode.rl) {
      parts.add('External policy');
    } else if (t.scanning) {
      parts.add('Scanning…');
    } else if (drive.active) {
      parts.add('Driving');
    } else if (settings.input == InputMode.tilt) {
      parts.add('Hold the pad to drive');
    } else {
      parts.add('Ready');
    }
    parts.add(t.noEcho ? 'clear ahead' : '${t.distanceCm} cm');
    if (t.limiting) parts.add('limit ${t.limitPct}%');
    return parts.join('  ·  ');
  }

  Widget _readout(BuildContext c, String label, int v) => Text(
        '$label ${v > 0 ? '+' : ''}$v',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: c.cs.foreground,
          decoration: TextDecoration.none,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );

  Widget _hud(BuildContext c) {
    return Stack(
      children: [
        Positioned.fill(child: GyroHud(drive: drive)),
        Positioned.fill(
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: Listenable.merge([drive, link]),
              builder: (context, _) => Stack(
                children: [
                  Align(
                    alignment: Alignment.topCenter,
                    child: Text(_status(), style: context.mutedStyle),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: _readout(context, 'L', drive.left),
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: _readout(context, 'R', drive.right),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bottom(BuildContext c) {
    final canScan = drive.mode == RobotMode.manual && link.connected;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSize(
          duration: settings.reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: double.infinity,
            child: beepsOpen
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    // one row that scrolls sideways: the centre never grows taller,
                    // and every pattern is a hold button (plays while held, loops)
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final b in kBuzzPatterns) ...[
                            if (b.index > 0) const SizedBox(width: 6),
                            SizedBox(
                              height: 38,
                              width: 116,
                              child: HoldButton(
                                compact: true,
                                scrollSafe: true,
                                icon: b.icon,
                                label: b.label,
                                onChanged: (down) => drive.holdBuzz(b.index, down),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              SizedBox(
                height: 44,
                width: 106,
                child: HoldButton(
                  compact: true,
                  scrollSafe: true,
                  icon: LucideIcons.megaphone,
                  label: 'Horn',
                  onChanged: drive.setHorn,
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 44,
                width: 104,
                child: PanelButton(
                  compact: true,
                  icon: LucideIcons.bell,
                  label: 'Beeps',
                  selected: beepsOpen,
                  onTap: () {
                    beepsOpen = !beepsOpen;
                    notifyListeners();
                  },
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 44,
                width: 96,
                child: PanelButton(
                  compact: true,
                  icon: LucideIcons.radar,
                  label: 'Scan',
                  enabled: canScan,
                  onTap: drive.scan,
                ),
              ),
              for (final i in settings.favorites.take(4)) ...[
                const SizedBox(width: 6),
                SizedBox(
                  height: 44,
                  width: 48,
                  child: PanelButton(
                    compact: true,
                    icon: kEmotes[i].icon,
                    label: '',
                    onTap: () => drive.playEmote(i),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
