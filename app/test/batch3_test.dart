import 'package:Williams/core/protocol.dart';
import 'package:Williams/core/tilt_curve.dart';
import 'package:flutter_test/flutter_test.dart';

double c(double deg) => tiltCurve(deg, deadZone: 6, fullAngle: 35, curve: 1.7);

void main() {
  group('tiltCurve', () {
    test('light tilts inside the dead zone do nothing', () {
      for (final d in [0.0, 1.0, 3.0, 5.9, 6.0, -2.0, -6.0]) {
        expect(c(d), 0, reason: '$d deg');
      }
    });

    test('starts at zero just outside the dead zone (no jump)', () {
      expect(c(6.5).abs(), lessThan(0.02));
    });

    test('the more you tilt, the faster it goes', () {
      var last = 0.0;
      for (var d = 7.0; d <= 35; d += 2) {
        final v = c(d);
        expect(v, greaterThan(last), reason: '$d deg');
        last = v;
      }
    });

    test('full speed at the full angle and beyond, and it stays capped', () {
      expect(c(35), closeTo(1, 1e-9));
      expect(c(60), 1);
      expect(c(-60), -1);
    });

    test('gentle at first: halfway tilt gives well under half speed', () {
      final mid = c(6 + (35 - 6) / 2);
      expect(mid, lessThan(0.4));
    });

    test('is symmetric for negative angles', () {
      expect(c(-20), closeTo(-c(20), 1e-12));
    });

    test('curve 1.0 is a straight line', () {
      final v = tiltCurve(20.5, deadZone: 6, fullAngle: 35, curve: 1.0);
      expect(v, closeTo(0.5, 1e-9));
    });
  });

  group('TiltAxis hysteresis', () {
    test('tiny values stay off, and do not flicker once on', () {
      final a = TiltAxis();
      expect(a.update(0.03), 0); // below on-threshold
      expect(a.update(0.06), 0.06); // switches on
      expect(a.update(0.03), 0.03); // stays on between off and on levels
      expect(a.update(0.01), 0); // falls below the off-threshold
      expect(a.update(0.03), 0); // needs the on-threshold again
    });
  });

  group('ScanResult.parse', () {
    test('parses a full 12 reading scan', () {
      final s = ScanResult.parse(
          'SCAN,30,120,95,80,60,45,200,200,70,55,40,90,110\n')!;
      expect(s.stepDeg, 30);
      expect(s.count, 12);
      expect(s.cm.first, 120);
      expect(s.bestIndex, 5); // first 200, since BEST has not arrived
    });

    test('BEST decides the best direction', () {
      final s = ScanResult.parse(
              'SCAN,30,120,95,80,60,45,200,200,70,55,40,90,110')!
          .withBest(180, 200);
      expect(s.bestIndex, 6);
      expect(s.bestCm, 200);
    });

    test('rejects truncated or damaged lines', () {
      expect(ScanResult.parse('SCAN,30,120,95,80'), isNull);
      expect(ScanResult.parse('SCAN,30,1,2,3,4,5,6,7,8,9,10,11,x'), isNull);
      expect(ScanResult.parse('T,100,0,100,0'), isNull);
    });
  });

  group('Telemetry.parse', () {
    test('reads the 5 field line', () {
      final t = Telemetry.parse('T,42,1,60,5')!;
      expect(t.distanceCm, 42);
      expect(t.mode, RobotMode.auto);
      expect(t.limitPct, 60);
      expect(t.limiting, true);
      expect(t.scanning, true);
    });
  });

  group('emotes', () {
    test('33 emotes, numbered 0..32 in order', () {
      expect(kEmotes.length, 33);
      for (var i = 0; i < kEmotes.length; i++) {
        expect(kEmotes[i].index, i);
      }
    });
  });

  group('stickDeadband', () {
    test('a thumb near the centre reads exactly zero', () {
      for (final v in [0.0, 0.03, 0.1, -0.1, -0.05]) {
        expect(stickDeadband(v), 0, reason: '$v');
      }
    });

    test('ramps from zero (no jump) up to full at the rim', () {
      expect(stickDeadband(0.11).abs(), lessThan(0.02));
      expect(stickDeadband(1), closeTo(1, 1e-9));
      expect(stickDeadband(-1), closeTo(-1, 1e-9));
      expect(stickDeadband(0.55), closeTo(0.5, 1e-9));
    });
  });

  group('commands', () {
    test('hold sounds and stop match the firmware protocol', () {
      expect(Cmd.horn(true), 'H,1\n');
      expect(Cmd.horn(false), 'H,0\n');
      expect(Cmd.buzz(5), 'B,5\n');
      expect(Cmd.silence, 'X\n');
      expect(Cmd.stop, 'P\n');
    });

    test('every buzzer pattern exists on the tank (BUZZER_PATTERN_COUNT = 6)', () {
      expect(kBuzzPatterns.length, 6);
      for (var i = 0; i < kBuzzPatterns.length; i++) {
        expect(kBuzzPatterns[i].index, i);
      }
    });

    test('match the firmware protocol', () {
      expect(Cmd.drive(-40, 55), 'M,-40,55\n');
      expect(Cmd.emote(32), 'E,32\n');
      expect(Cmd.rotate(90), 'R,90\n');
      expect(Cmd.rotate(999), 'R,360\n');
      expect(Cmd.turnCalibration(80), 'C,80\n');
      expect(Cmd.mode(RobotMode.rl), 'O,2\n');
    });
  });
}
