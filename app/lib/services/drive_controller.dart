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
///
/// The horn and the buzzer patterns are hold sounds in the same spirit: while
/// the button is held the command is repeated 5 times per second, and the tank
/// silences itself 0.5 s after the last one, so a lost release can never leave
/// it buzzing.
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

  /// The buzzer pattern that is being held right now (null = none).
  int? get buzzing => _buzzPattern;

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
  int _stopRepeats = 0; // extra M,0,0 after a release
  int _pRepeats = 0; // extra P after a Stop
  int _hornOffRepeats = 0;
  int _buzzOffRepeats = 0;
  int _tickN = 0;
  int? _buzzPattern;
  double _manualT = 0;
  double _manualS = 0;
  DateTime _modeSetAt = DateTime.fromMillisecondsSinceEpoch(0);
  RobotMode? _pendingMode; // mode we asked for and the tank has not confirmed yet
  int _modeTries = 0;
  DateTime _modeRetryAt = DateTime.fromMillisecondsSinceEpoch(0);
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

  /// Make the current phone pose the "stopped" pose. The tank is told to stand
  /// still too, so Neutral is also a safe "calm down" button.
  void calibrate() {
    tilt.setNeutral();
    link.send(Cmd.drive(0, 0));
    notifyListeners();
  }

  void setMode(RobotMode m) {
    if (m == mode) return;
    release();
    mode = m;
    _modeSetAt = DateTime.now();
    _askForMode(m);
    notifyListeners();
  }

  /// Tell the tank which mode we want, and keep asking (3 retries) until its
  /// telemetry shows it: the link has no acknowledgements, so one lost line
  /// would otherwise bounce the mode switch back after a second.
  void _askForMode(RobotMode m) {
    _pendingMode = m;
    _modeTries = 3;
    _modeRetryAt = DateTime.now().add(const Duration(milliseconds: 450));
    link.send(Cmd.mode(m));
  }

  /// Back to manual and stop everything (also the "Stop" of auto mode).
  /// Also lets go of every held direction, the horn and the buzzer.
  void stopAll() {
    _dirs.clear();
    release();
    _manualT = 0;
    _manualS = 0;
    throttle = 0;
    steer = 0;
    left = 0;
    right = 0;
    horn = false;
    _hornHaptic?.cancel();
    _hornHaptic = null;
    _buzzPattern = null;
    mode = RobotMode.manual;
    _modeSetAt = DateTime.now();
    _pendingMode = null;
    link.send(Cmd.drive(0, 0));
    link.send(Cmd.stop);
    _pRepeats = 2; // no acknowledgements on the link: say it three times
    _stopRepeats = 3;
    notifyListeners();
  }

  /// Horn: a hold sound (see the class comment).
  void setHorn(bool on) {
    if (horn == on) return;
    horn = on;
    if (on) {
      _hornOffRepeats = 0;
      link.send(Cmd.horn(true));
    } else {
      link.send(Cmd.horn(false));
      _hornOffRepeats = 2;
    }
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

  /// A buzzer pattern (see [kBuzzPatterns]) while its button is held: it loops
  /// until you let go.
  void holdBuzz(int pattern, bool down) {
    if (down) {
      if (_buzzPattern == pattern) return;
      _buzzPattern = pattern;
      _buzzOffRepeats = 0;
      if (settings.haptics) HapticFeedback.selectionClick();
      link.send(Cmd.buzz(pattern));
    } else if (_buzzPattern == pattern) {
      _buzzPattern = null;
      link.send(Cmd.silence);
      _buzzOffRepeats = 2;
    }
    notifyListeners();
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
    if (_buzzPattern != null) {
      _buzzPattern = null;
      link.send(Cmd.silence);
      _buzzOffRepeats = 2;
      notifyListeners();
    }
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
    _tickN++;

    // just connected: put the tank in manual mode with the right protection
    final isConnected = link.connected;
    if (isConnected && !_wasConnected) {
      mode = RobotMode.manual;
      _modeSetAt = DateTime.now();
      _pendingMode = null;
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
          t = _manualT;
          s = _manualS;
        case InputMode.joystick:
          // a thumb resting near the centre must not twitch the tracks
          t = stickDeadband(_manualT);
          s = stickDeadband(_manualS);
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

      // hold sounds: keep the tank's dead-man timer fed (it needs one line per
      // 0.5 s; we send 5 per second so a dropped line does not matter)
      if (_tickN % 4 == 0) {
        if (horn) link.send(Cmd.horn(true), droppable: true);
        final b = _buzzPattern;
        if (b != null) link.send(Cmd.buzz(b), droppable: true);
      }
      // releases and stops are said a few times, there is no acknowledgement
      if (_hornOffRepeats > 0) {
        _hornOffRepeats--;
        link.send(Cmd.horn(false));
      }
      if (_buzzOffRepeats > 0) {
        _buzzOffRepeats--;
        link.send(Cmd.silence);
      }
      if (_pRepeats > 0) {
        _pRepeats--;
        link.send(Cmd.stop);
      }
    }

    // a mode switch the tank has not confirmed yet: ask again, a few times
    final pm = _pendingMode;
    if (pm != null && link.connected) {
      if (link.telemetryFresh && link.telemetry.mode == pm) {
        _pendingMode = null;
      } else if (!DateTime.now().isBefore(_modeRetryAt)) {
        if (_modeTries > 0) {
          _modeTries--;
          _modeRetryAt = DateTime.now().add(const Duration(milliseconds: 450));
          link.send(Cmd.mode(pm));
        } else {
          _pendingMode = null; // gave up: the tank's own mode wins below
          _modeSetAt = DateTime.fromMillisecondsSinceEpoch(0);
        }
      }
    }

    // the tank can fall back to manual by itself (phone silent, stop command)
    if (_pendingMode == null &&
        link.telemetryFresh &&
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
    link.send(Cmd.silence);
    link.send(Cmd.stop);
    super.dispose();
  }
}
