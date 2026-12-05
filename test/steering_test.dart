import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:car_race/game/steering.dart';

/// Gravity in device axes for landscape (screen rotation 90) when the phone
/// leans back by [pitchDeg] from upright and is turned like a wheel by
/// [wheelDeg] (positive = right).
List<double> gravity(double wheelDeg, double pitchDeg) {
  const g = 9.81;
  final w = wheelDeg * math.pi / 180, p = pitchDeg * math.pi / 180;
  return [g * math.cos(w) * math.cos(p), g * math.sin(w) * math.cos(p), g * math.sin(p)];
}

double settle(TiltSteering s, List<double> v, {bool calibrate = false}) {
  var out = 0.0;
  for (var i = 0; i < 200; i++) {
    out = s.update(x: v[0], y: v[1], z: v[2], angle: 90, invert: false, sensitivity: 1, dt: 1 / 60, calibrate: calibrate);
  }
  return out;
}

void main() {
  test('wheel angle is the same upright or leaning back', () {
    for (final pitch in [0.0, 30.0, 55.0]) {
      final s = TiltSteering();
      settle(s, gravity(10, pitch));
      expect(s.angleDeg, closeTo(10, 0.5), reason: 'pitch $pitch');
    }
  });

  test('full turn at 14 degrees, nothing inside the dead zone', () {
    expect(settle(TiltSteering(), gravity(14, 30)), closeTo(1, 0.02));
    expect(settle(TiltSteering(), gravity(-14, 30)), closeTo(-1, 0.02));
    expect(settle(TiltSteering(), gravity(2.0, 30)).abs(), lessThan(0.01));
  });

  test('countdown calibration makes the held angle straight ahead', () {
    final s = TiltSteering();
    settle(s, gravity(8, 40), calibrate: true);
    expect(settle(s, gravity(8, 40)).abs(), lessThan(0.02));
    expect(settle(s, gravity(8 + 14, 40)), closeTo(1, 0.05));
  });
}
