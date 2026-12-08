import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum InputMode { tilt, buttons, joystick }

/// User settings, saved on the phone.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs) {
    final i = _prefs.getInt('input') ?? 0;
    input = InputMode.values[i.clamp(0, InputMode.values.length - 1)];
    tiltDeadZone = (_prefs.getDouble('tiltDeadZone') ?? kDefaultDeadZone)
        .clamp(kMinDeadZone, kMaxDeadZone)
        .toDouble();
    tiltFullAngle = (_prefs.getDouble('tiltFullAngle') ?? kDefaultFullAngle)
        .clamp(kMinFullAngle, kMaxFullAngle)
        .toDouble();
    tiltCurve = (_prefs.getDouble('tiltCurve') ?? kDefaultCurve)
        .clamp(kMinCurve, kMaxCurve)
        .toDouble();
    maxSpeed = _prefs.getDouble('maxSpeed') ?? 100;
    autoNeutral = _prefs.getBool('autoNeutral') ?? true;
    invertSteer = _prefs.getBool('invertSteer') ?? false;
    invertThrottle = _prefs.getBool('invertThrottle') ?? false;
    protection = _prefs.getBool('protection') ?? true;
    haptics = _prefs.getBool('haptics') ?? true;
    keepAwake = _prefs.getBool('keepAwake') ?? true;
    reduceMotion = _prefs.getBool('reduceMotion') ?? false;
    favorites = (_prefs.getStringList('favorites') ?? const <String>[])
        .map(int.tryParse)
        .whereType<int>()
        .where((i) => i >= 0 && i < 33)
        .toList();
  }

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  // Tilt tuning limits (degrees, and the exponent of the response curve).
  static const double kMinDeadZone = 2;
  static const double kMaxDeadZone = 15;
  static const double kDefaultDeadZone = 6;

  static const double kMinFullAngle = 20;
  static const double kMaxFullAngle = 60;
  static const double kDefaultFullAngle = 35;

  /// 1.0 = straight line, higher = gentler near the dead zone, steeper at the end.
  static const double kMinCurve = 1.0;
  static const double kMaxCurve = 3.0;
  static const double kDefaultCurve = 1.7;

  final SharedPreferences _prefs;

  InputMode input = InputMode.tilt;

  /// Tilt (degrees) around the neutral pose that is ignored completely.
  double tiltDeadZone = kDefaultDeadZone;

  /// Tilt (degrees) that gives 100 % speed.
  double tiltFullAngle = kDefaultFullAngle;

  /// Response curve exponent: speed = ((tilt - dead) / (full - dead)) ^ curve.
  double tiltCurve = kDefaultCurve;

  /// Speed cap in percent, applied to every input type.
  double maxSpeed = 100;

  /// The pose you hold when you touch the screen becomes "neutral".
  bool autoNeutral = true;
  bool invertSteer = false;
  bool invertThrottle = false;

  /// Obstacle protection on the tank (the HC-SR04 speed governor).
  bool protection = true;
  bool haptics = true;
  bool keepAwake = true;

  /// Skip the slide animations (for slow phones).
  bool reduceMotion = false;

  /// Emote numbers pinned to the Drive screen (long-press an emote).
  List<int> favorites = [];

  void toggleFavorite(int emote) => update(() {
        if (!favorites.remove(emote)) favorites.add(emote);
      });
  /// Back to the tilt defaults (dead zone 6 deg, full speed at 35 deg).
  void resetTilt() => update(() {
        tiltDeadZone = kDefaultDeadZone;
        tiltFullAngle = kDefaultFullAngle;
        tiltCurve = kDefaultCurve;
      });

  /// Change one or more fields, then save and notify.
  void update(void Function() change) {
    change();
    // keep the dead zone clearly below the full-speed angle
    if (tiltFullAngle < tiltDeadZone + 5) tiltFullAngle = tiltDeadZone + 5;
    _prefs.setInt('input', input.index);
    _prefs.setDouble('tiltDeadZone', tiltDeadZone);
    _prefs.setDouble('tiltFullAngle', tiltFullAngle);
    _prefs.setDouble('tiltCurve', tiltCurve);
    _prefs.setDouble('maxSpeed', maxSpeed);
    _prefs.setBool('autoNeutral', autoNeutral);
    _prefs.setBool('invertSteer', invertSteer);
    _prefs.setBool('invertThrottle', invertThrottle);
    _prefs.setBool('protection', protection);
    _prefs.setBool('haptics', haptics);
    _prefs.setBool('keepAwake', keepAwake);
    _prefs.setBool('reduceMotion', reduceMotion);
    _prefs.setStringList('favorites', favorites.map((i) => '$i').toList());
    notifyListeners();
  }
}
