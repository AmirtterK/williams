import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Phone tilt from the Android accelerometer (native channel in MainActivity.kt).
///
/// The native side already rotates the readings to match the screen, so this
/// works in both landscape directions:
///   x = towards the right edge of the screen, y = towards the top edge.
///
/// Angles (degrees, relative to the neutral pose):
///   pitch  negative when the top edge tips AWAY from you  -> drive forward
///   roll   negative when the right edge tips DOWN         -> steer right
class TiltService {
  static const EventChannel _events = EventChannel('williams/tilt');
  static const MethodChannel _system = MethodChannel('williams/system');

  StreamSubscription<dynamic>? _sub;
  double _sx = 0, _sy = 0, _sz = 9.81;
  bool _have = false;
  double _roll0 = 0, _pitch0 = 0;

  bool available = true;
  bool get hasData => _have;

  double get _rollAbs =>
      math.atan2(_sx, math.sqrt(_sy * _sy + _sz * _sz)) * 180 / math.pi;
  double get _pitchAbs =>
      math.atan2(_sy, math.sqrt(_sx * _sx + _sz * _sz)) * 180 / math.pi;

  /// Degrees away from the neutral pose.
  double get roll => _rollAbs - _roll0;
  double get pitch => _pitchAbs - _pitch0;

  /// Make the current pose the "stopped" pose.
  void setNeutral() {
    _roll0 = _rollAbs;
    _pitch0 = _pitchAbs;
  }

  void start() {
    _sub ??= _events.receiveBroadcastStream().listen(
      _onEvent,
      onError: (Object _) => available = false,
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _have = false;
  }

  void _onEvent(dynamic e) {
    final l = e as List<dynamic>;
    final x = (l[0] as num).toDouble();
    final y = (l[1] as num).toDouble();
    final z = (l[2] as num).toDouble();
    if (!_have) {
      _sx = x;
      _sy = y;
      _sz = z;
      _have = true;
      setNeutral();
      return;
    }
    const a = 0.25; // low-pass filter, smooths hand shake
    _sx += a * (x - _sx);
    _sy += a * (y - _sy);
    _sz += a * (z - _sz);
  }

  /// Keep the screen on while driving.
  static Future<void> keepScreenOn(bool on) async {
    try {
      await _system.invokeMethod<void>('keepScreenOn', on);
    } catch (_) {}
  }
}
