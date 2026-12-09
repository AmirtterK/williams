import 'dart:math' as math;

/// Maps a tilt angle to a drive value in -1..1.
///
///  * inside [deadZone] degrees: exactly 0 (light tilts do nothing)
///  * from there to [fullAngle]: a smooth ramp that starts at 0, so there is no
///    sudden jump when you leave the dead zone. [curve] > 1 makes the start
///    gentler and the end steeper: the more you tilt, the faster it goes.
///  * past [fullAngle]: 1.0
///
/// A small Schmitt trigger ([TiltAxis]) stops tiny outputs from flickering
/// between 0 and a value that the motors cannot even turn on.
double tiltCurve(
  double degrees, {
  required double deadZone,
  required double fullAngle,
  required double curve,
}) {
  final full = math.max(fullAngle, deadZone + 1);
  final a = degrees.abs();
  if (a <= deadZone) return 0;
  final n = ((a - deadZone) / (full - deadZone)).clamp(0.0, 1.0).toDouble();
  final v = math.pow(n, curve).toDouble();
  return degrees < 0 ? -v : v;
}

/// Dead zone for the on-screen joystick (-1..1).
///
/// Inside [zone] the stick reads exactly 0, so a thumb resting near the centre
/// does not make the tracks twitch (the tank maps any non-zero speed to at
/// least ~35 % motor power). Outside it the value ramps from 0 to 1, so there is
/// no jump when leaving the dead zone.
double stickDeadband(double v, {double zone = 0.10}) {
  final a = v.abs();
  if (a <= zone) return 0;
  final n = ((a - zone) / (1 - zone)).clamp(0.0, 1.0).toDouble();
  return v < 0 ? -n : n;
}

/// One tilt axis with hysteresis on the output.
///
/// Below [onAt] the axis stays at 0. Once it has gone above [onAt] it keeps
/// reporting until it falls under [offAt]. That removes the on/off flicker you
/// would get from hand tremor right at the edge of the dead zone.
class TiltAxis {
  TiltAxis({this.onAt = 0.05, this.offAt = 0.02});

  final double onAt;
  final double offAt;
  bool _on = false;

  double update(double v) {
    final a = v.abs();
    if (_on) {
      if (a < offAt) {
        _on = false;
        return 0;
      }
      return v;
    }
    if (a >= onAt) {
      _on = true;
      return v;
    }
    return 0;
  }

  void reset() => _on = false;
}
