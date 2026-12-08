import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/protocol.dart';
import '../core/settings.dart';
import '../core/tilt_curve.dart';
import 'robot_link.dart';
import 'tilt_service.dart';

/// Directions of the on-screen pad.
enum DriveDir { forward, back, left, right }

/// Turns whatever the user is doing (tilt, D-pad, joystick) into left/right
/// motor percentages and streams them to the tank 20 times per second.
///
/// "Active" is the dead-man switch: tilt only counts while a finger is on the
/// screen, buttons only while pressed, the joystick only while touched. The
/// moment it goes false the tank gets a stop.
class DriveController extends ChangeNotifier with WidgetsBindingObserver {
  DriveController({required this.link, required this.settings}) {
    WidgetsBinding.instance.addObserver(this);
    tilt.start();
    settings.addListener(_onSettings);
    _lastProtection = settings.protection;
    _lastKeepAwake = settings.keepAwake;
    TiltService.keepScreenOn(settings.keepAwake);
    link.send(Cmd.mode(RobotMode.manual));
    link.send(Cmd.protection(settings.protection));
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
  }

  final RobotLink link;
  final AppSettings settings;
  final TiltService tilt = TiltService();

  RobotMode mode = RobotMode.manual;
  bool active = false;
  bool horn = false;

  /// Normalised input, -1..1 (forward / right positive). For the on-screen pad.
  double throttle = 0;
  double steer = 0;

  /// What is being sent, -100..100.
  int left = 0;
  int right = 0;

  Timer? _timer;
  Timer? _hornHaptic;
  bool _wasConnected = false;
  final Set<DriveDir> _dirs = {};
  int _stopRepeats = 0;
  double _manualT = 0;
  double _manualS = 0;
  DateTime _modeSetAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _lastProtection = true;
  bool _lastKeepAwake = true;

  final TiltAxis _throttleAxis = TiltAxis();
  final TiltAxis _steerAxis = TiltAxis();

  // ------------------------------------------------------------- user input

  /// Finger down (tilt surface, joystick, or any button).
  void press() {
    if (active) return;
    if (settings.input == InputMode.tilt && settings.autoNeutral) {
      tilt.setNeutral();
    }
    _throttleAxis.reset();
    _steerAxis.reset();
    active = true;
    _stopRepeats = 0;
    if (settings.haptics) HapticFeedback.selectionClick();
    notifyListeners();
  }

  /// Finger up: stop right away.
  void release() {
    if (!active) return;
    active = false;
    _manualT = 0;
    _manualS = 0;
    throttle = 0;
    steer = 0;
    left = 0;
    right = 0;
    _stopRepeats = 3;
    link.send(Cmd.drive(0, 0));
    notifyListeners();
  }

  /// D-pad / joystick values. [down] is false when nothing is pressed.
  void setManual(double t, double s, {required bool down}) {
    _manualT = t;
    _manualS = s;
    if (down) {
      press();
    } else {
      release();
    }
  }

  /// Make the current phone pose the "stopped" pose.
  void calibrate() {
    tilt.setNeutral();
    notifyListeners();
  }

  void setMode(RobotMode m) {
    if (m == mode) return;
    release();
    mode = m;
    _modeSetAt = DateTime.now();
    link.send(Cmd.mode(m));
    notifyListeners();
  }

  /// Back to manual and stop everything (also the "Stop" of auto mode).
  void stopAll() {
    release();
    mode = RobotMode.manual;
    _modeSetAt = DateTime.now();
    link.send(Cmd.stop);
    notifyListeners();
  }

  void setHorn(bool on) {
    if (horn == on) return;
    horn = on;
    link.send(Cmd.horn(on));
    _hornHaptic?.cancel();
    _hornHaptic = null;
    if (on && settings.haptics) {
      HapticFeedback.mediumImpact();
      // a light buzz in the hand while the horn is held
      _hornHaptic = Timer.periodic(
        const Duration(milliseconds: 90),
        (_) => HapticFeedback.lightImpact(),
      );
    }
    notifyListeners();
  }

  /// Play one of the tank's buzzer patterns (see [kBuzzPatterns]).
  void playBuzz(int pattern) {
    if (settings.haptics) HapticFeedback.selectionClick();
    link.send(Cmd.buzz(pattern));
  }

  /// On-screen pad: a direction button went down or up.
  void holdDir(DriveDir d, bool down) {
    if (down) {
      _dirs.add(d);
    } else {
      _dirs.remove(d);
    }
    final t = (_dirs.contains(DriveDir.forward) ? 1.0 : 0.0) -
        (_dirs.contains(DriveDir.back) ? 1.0 : 0.0);
    final s = (_dirs.contains(DriveDir.right) ? 1.0 : 0.0) -
        (_dirs.contains(DriveDir.left) ? 1.0 : 0.0);
    setManual(t, s, down: _dirs.isNotEmpty);
  }

  /// Let go of everything: used when the page changes or the app is paused.
  void releaseAll() {
    _dirs.clear();
    release();
    setHorn(false);
  }

  void playEmote(int index) => link.send(Cmd.emote(index));

  /// 360 degree scan. Only the manual mode starts one (the tank ignores it
  /// in auto mode, where it scans by itself).
  void scan() {
    if (mode != RobotMode.manual) return;
    release();
    link.requestScan();
  }

  /// Turn on the spot, + = left, - = right.
  void rotateBy(int degrees) {
    if (mode != RobotMode.manual) return;
    release();
    link.rotate(degrees);
  }

  // ------------------------------------------------------------------- loop

  void _tick() {
    // just connected: put the tank in manual mode with the right protection
    final isConnected = link.connected;
    if (isConnected && !_wasConnected) {
      mode = RobotMode.manual;
      _modeSetAt = DateTime.now();
      link.send(Cmd.mode(RobotMode.manual));
      link.send(Cmd.protection(settings.protection));
    }
    _wasConnected = isConnected;

    double t = 0;
    double s = 0;

    if (mode == RobotMode.manual && active) {
      switch (settings.input) {
        case InputMode.tilt:
          if (tilt.hasData) {
            // top edge away from you = forward, right edge down = right
            t = tiltCurve(
              -tilt.pitch,
              deadZone: settings.tiltDeadZone,
              fullAngle: settings.tiltFullAngle,
              curve: settings.tiltCurve,
            );
            s = tiltCurve(
              -tilt.roll,
              deadZone: settings.tiltDeadZone,
              fullAngle: settings.tiltFullAngle,
              curve: settings.tiltCurve,
            );
            t = _throttleAxis.update(t);
            s = _steerAxis.update(s);
            if (settings.invertThrottle) t = -t;
            if (settings.invertSteer) s = -s;
          }
        case InputMode.buttons:
        case InputMode.joystick:
          t = _manualT;
          s = _manualS;
      }
    }
    throttle = t;
    steer = s;

    // tank steering: both tracks forward, differential for turning
    var l = t + s;
    var r = t - s;
    final m = math.max(l.abs(), r.abs());
    if (m > 1) {
      l /= m;
      r /= m;
    }
    final k = settings.maxSpeed / 100;
    left = (l * 100 * k).round();
    right = (r * 100 * k).round();

    if (link.connected) {
      if (mode == RobotMode.manual && active) {
        link.sendDrive(left, right);
      } else if (_stopRepeats > 0) {
        _stopRepeats--;
        link.send(Cmd.drive(0, 0));
      }
    }

    // the tank can fall back to manual by itself (phone silent, stop command)
    if (link.telemetryFresh &&
        DateTime.now().difference(_modeSetAt) > const Duration(seconds: 1) &&
        link.telemetry.mode != mode) {
      mode = link.telemetry.mode;
    }

    notifyListeners();
  }

  void _onSettings() {
    if (settings.protection != _lastProtection) {
      _lastProtection = settings.protection;
      link.send(Cmd.protection(settings.protection));
    }
    if (settings.keepAwake != _lastKeepAwake) {
      _lastKeepAwake = settings.keepAwake;
      TiltService.keepScreenOn(settings.keepAwake);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      releaseAll();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    settings.removeListener(_onSettings);
    _timer?.cancel();
    _hornHaptic?.cancel();
    tilt.stop();
    TiltService.keepScreenOn(false);
    link.send(Cmd.horn(false));
    link.send(Cmd.stop);
    super.dispose();
  }
}
