import 'dart:math' as math;

/// Turns raw accelerometer values into a steering value in -1..1
/// (positive = turn right).
///
/// Browsers disagree on the sign of the accelerometer axes. When the screen
/// faces up, gravity shows on z: positive in the W3C convention and negative
/// in the inverted one. We follow that sign, so steering works either way.
class TiltSteering {
  double _convention = 1;
  double value = 0;

  double update({
    required double x,
    required double y,
    required double z,
    required double angle,
    required bool invert,
    required double sensitivity,
    required double dt,
  }) {
    if (z > 3) _convention = 1;
    if (z < -3) _convention = -1;

    final a = angle.round();
    double raw;
    if (a == 90) {
      raw = y;
    } else if (a == -90 || a == 270) {
      raw = -y;
    } else {
      raw = -x; // portrait fallback
    }
    raw *= _convention;
    if (invert) raw = -raw;

    // Full lock needs ~45° of tilt; small tilts give fine control.
    const dead = 0.8;
    final full = 7.0 / sensitivity;
    final mag = ((raw.abs() - dead) / (full - dead)).clamp(0.0, 1.0);
    final target = raw.sign * math.pow(mag, 1.6).toDouble();
    value += (target - value) * math.min(1.0, dt * 8);
    return value;
  }
}
