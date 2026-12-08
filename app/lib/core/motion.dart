import 'package:flutter/animation.dart';

/// Every animation timing of the app lives here. Tune on the real phone.
abstract final class Motion {
  /// Controls sliding OUT to the screen edges (fade to 0).
  static const Duration swapOut = Duration(milliseconds: 260);

  /// Controls sliding IN from the screen edges (fade up).
  static const Duration swapIn = Duration(milliseconds: 420);

  static const Curve outCurve = Curves.easeInCubic;
  static const Curve inCurve = Curves.easeOutCubic;

  /// The right-hand group starts this fraction of the animation later than the
  /// left-hand group (0.12 of 420 ms is about 50 ms).
  static const double stagger = 0.12;

  /// Gyro HUD smoothing: higher = snappier, lower = more liquid.
  static const double hudEase = 14;

  /// Points kept in the HUD dot trail.
  static const int trailLength = 22;

  /// Small state changes (button press, segment change).
  static const Duration quick = Duration(milliseconds: 160);

  /// Page-to-page fade (connect <-> home).
  static const Duration page = Duration(milliseconds: 350);
}
