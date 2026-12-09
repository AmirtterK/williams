import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Who drives the tank.
enum RobotMode { manual, auto, rl }

/// One telemetry line from the tank: `T,cm,mode,limit%,flags`.
class Telemetry {
  const Telemetry({
    this.distanceCm = 999,
    this.mode = RobotMode.manual,
    this.limitPct = 100,
    this.flags = 0,
  });

  static const int flagLimiting = 1;
  static const int flagNoEcho = 2;
  static const int flagScanning = 4;
  static const int flagGovernorOff = 8;

  final int distanceCm; // 999 = no echo
  final RobotMode mode;
  final int limitPct;
  final int flags;

  bool get noEcho => distanceCm >= 999 || (flags & flagNoEcho) != 0;
  bool get limiting => (flags & flagLimiting) != 0;
  bool get scanning => (flags & flagScanning) != 0;
  bool get governorOff => (flags & flagGovernorOff) != 0;

  static Telemetry? parse(String line) {
    final p = line.trim().split(',');
    if (p.length != 5 || p[0] != 'T') return null;
    final d = int.tryParse(p[1]);
    final m = int.tryParse(p[2]);
    final l = int.tryParse(p[3]);
    final f = int.tryParse(p[4]);
    if (d == null || m == null || l == null || f == null) return null;
    return Telemetry(
      distanceCm: d,
      mode: RobotMode.values[m.clamp(0, RobotMode.values.length - 1)],
      limitPct: l.clamp(0, 100),
      flags: f,
    );
  }
}

/// The result of one 360 degree scan: `SCAN,step,c0,c1,...`.
///
/// c0 is straight ahead, then every [stepDeg] degrees to the LEFT
/// (counter-clockwise seen from above). 200 cm means "clear / no echo".
class ScanResult {
  const ScanResult({
    required this.stepDeg,
    required this.cm,
    required this.at,
    this.bestAngle,
    this.bestCm,
  });

  static const int clearCm = 200;

  final int stepDeg;
  final List<int> cm;
  final DateTime at;

  /// From the BEST line (arrives right after SCAN). Degrees to the left.
  final int? bestAngle;
  final int? bestCm;

  int get count => cm.length;

  /// Index of the most open direction. Uses BEST when we have it, otherwise
  /// the largest reading (the first one wins a tie, so straight ahead is
  /// preferred).
  int get bestIndex {
    if (bestAngle != null && stepDeg > 0) {
      return (bestAngle! ~/ stepDeg).clamp(0, count - 1);
    }
    var b = 0;
    for (var i = 1; i < cm.length; i++) {
      if (cm[i] > cm[b]) b = i;
    }
    return b;
  }

  ScanResult withBest(int angle, int distance) => ScanResult(
        stepDeg: stepDeg,
        cm: cm,
        at: at,
        bestAngle: angle,
        bestCm: distance,
      );

  static ScanResult? parse(String line) {
    final p = line.trim().split(',');
    if (p.length < 4 || p[0] != 'SCAN') return null;
    final step = int.tryParse(p[1]);
    if (step == null || step <= 0 || step > 180) return null;
    final values = <int>[];
    for (var i = 2; i < p.length; i++) {
      final v = int.tryParse(p[i]);
      if (v == null) return null;
      values.add(v.clamp(0, clearCm));
    }
    // a full circle is 360/step readings; refuse a line that got cut short
    if (values.length != 360 ~/ step) return null;
    return ScanResult(stepDeg: step, cm: values, at: DateTime.now());
  }
}

/// Command lines sent to the tank (see comms.h on the Arduino).
abstract final class Cmd {
  static String drive(int left, int right) => 'M,$left,$right\n';
  /// Horn. A HOLD sound: send `horn(true)` about 5 times per second while the
  /// button is held (the tank goes quiet 0.5 s after the last one by itself).
  static String horn(bool on) => 'H,${on ? 1 : 0}\n';

  /// Buzzer pattern 0..5 (see [kBuzzPatterns]). Also a HOLD sound: it loops
  /// while it is repeated ~5 times per second, and stops 0.5 s after the last.
  static String buzz(int pattern) => 'B,$pattern\n';

  /// Silence the buzzer right now.
  static const String silence = 'X\n';
  static String emote(int index) => 'E,$index\n';
  static String mode(RobotMode m) => 'O,${m.index}\n';
  static String protection(bool on) => 'G,${on ? 1 : 0}\n';

  /// Spin 360 degrees and report what is around.
  static const String scan = 'W\n';

  /// Rotate by [deg] degrees, + = left, - = right (firmware clamps to +-360).
  static String rotate(int deg) => 'R,${deg.clamp(-360, 360)}\n';

  /// Turn calibration in tenths of a millisecond per degree (80 = 8.0 ms).
  static String turnCalibration(int tenths) => 'C,$tenths\n';

  /// Ask the tank for its current calibration (answer: `CFG,n`).
  static const String askConfig = '?\n';

  static const String stop = 'P\n';
  static const String keepAlive = 'K\n';
}

/// A buzzer pattern. The numbers match BZ_PATTERNS in buzzer.h.
class BuzzPattern {
  const BuzzPattern(this.index, this.label, this.icon);
  final int index;
  final String label;
  final IconData icon;
}

const List<BuzzPattern> kBuzzPatterns = [
  BuzzPattern(0, 'Beep', LucideIcons.bell),
  BuzzPattern(1, 'Found me', LucideIcons.bellRing),
  BuzzPattern(2, 'Triple', LucideIcons.bellPlus),
  BuzzPattern(3, 'Long', LucideIcons.volume2),
  BuzzPattern(4, 'Alarm', LucideIcons.siren),
  BuzzPattern(5, 'SOS', LucideIcons.lifeBuoy),
];

/// One OLED emote of the tank. The numbers match EMOTE_* in eyes_core.h.
class EmoteInfo {
  const EmoteInfo(this.index, this.label, this.icon, this.group);
  final int index;
  final String label;
  final IconData icon;
  final EmoteGroup group;
}

enum EmoteGroup {
  classic('Classic'),
  mood('Moods'),
  fun('Fun');

  const EmoteGroup(this.title);
  final String title;
}

const List<EmoteInfo> kEmotes = [
  // 0..8 classic
  EmoteInfo(0, 'Wake up', LucideIcons.sunrise, EmoteGroup.classic),
  EmoteInfo(1, 'Center', LucideIcons.crosshair, EmoteGroup.classic),
  EmoteInfo(2, 'Look right', LucideIcons.arrowRight, EmoteGroup.classic),
  EmoteInfo(3, 'Look left', LucideIcons.arrowLeft, EmoteGroup.classic),
  EmoteInfo(4, 'Blink', LucideIcons.eye, EmoteGroup.classic),
  EmoteInfo(5, 'Fast blink', LucideIcons.zap, EmoteGroup.classic),
  EmoteInfo(6, 'Happy', LucideIcons.smile, EmoteGroup.classic),
  EmoteInfo(7, 'Sleep', LucideIcons.moon, EmoteGroup.classic),
  EmoteInfo(8, 'Look around', LucideIcons.scan, EmoteGroup.classic),
  // 9..20 moods
  EmoteInfo(9, 'Angry', LucideIcons.angry, EmoteGroup.mood),
  EmoteInfo(10, 'Sad', LucideIcons.frown, EmoteGroup.mood),
  EmoteInfo(11, 'Love', LucideIcons.heart, EmoteGroup.mood),
  EmoteInfo(12, 'Surprised', LucideIcons.circleAlert, EmoteGroup.mood),
  EmoteInfo(13, 'Wink', LucideIcons.eyeOff, EmoteGroup.mood),
  EmoteInfo(14, 'Sleepy (zzz)', LucideIcons.bedDouble, EmoteGroup.mood),
  EmoteInfo(15, 'Dizzy', LucideIcons.refreshCw, EmoteGroup.mood),
  EmoteInfo(16, 'Glide', LucideIcons.move, EmoteGroup.mood),
  EmoteInfo(17, 'Bounce', LucideIcons.chevronsUp, EmoteGroup.mood),
  EmoteInfo(18, 'Stars', LucideIcons.star, EmoteGroup.mood),
  EmoteInfo(19, 'Suspicious', LucideIcons.search, EmoteGroup.mood),
  EmoteInfo(20, 'Knocked out', LucideIcons.x, EmoteGroup.mood),
  // 21..32 fun
  EmoteInfo(21, 'Glitch', LucideIcons.activity, EmoteGroup.fun),
  EmoteInfo(22, 'Shy', LucideIcons.flower, EmoteGroup.fun),
  EmoteInfo(23, 'Crying', LucideIcons.droplets, EmoteGroup.fun),
  EmoteInfo(24, 'Cool', LucideIcons.glasses, EmoteGroup.fun),
  EmoteInfo(25, 'Scanner', LucideIcons.radar, EmoteGroup.fun),
  EmoteInfo(26, 'Heartbeat', LucideIcons.heartPulse, EmoteGroup.fun),
  EmoteInfo(27, 'Laughing', LucideIcons.laugh, EmoteGroup.fun),
  EmoteInfo(28, 'Eye roll', LucideIcons.rotateCw, EmoteGroup.fun),
  EmoteInfo(29, 'Derp', LucideIcons.meh, EmoteGroup.fun),
  EmoteInfo(30, 'Thinking', LucideIcons.brain, EmoteGroup.fun),
  EmoteInfo(31, 'Kisses', LucideIcons.sparkle, EmoteGroup.fun),
  EmoteInfo(32, 'Excited', LucideIcons.partyPopper, EmoteGroup.fun),
];
