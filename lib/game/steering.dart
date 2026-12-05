import 'dart:math' as math;

/// Turns raw accelerometer values into a steering value in -1..1
/// (positive = turn right).
///
/// Tuning follows common mobile racing practice:
/// * work in degrees of tilt, not raw acceleration, so shakes and bumps
///   matter less;
/// * measure the turn like a steering wheel (rotation in the screen plane),
///   so it feels the same whether the phone is held upright or leaning back;
/// * a neutral angle captured during the countdown, so the player can hold
///   the phone however is comfortable;
/// * a small dead zone (2.5°) against jitter and a small full-lock angle
///   (14° by default), with a curve so small tilts give gentle corrections, so the phone never needs to turn far enough for the
///   screen to rotate.
///
/// Browsers disagree on the sign of the accelerometer axes. When the screen
/// faces up, gravity shows on z: positive in the W3C convention and negative
/// in the inverted one. We follow that sign, so steering works either way.
class TiltSteering {
  static const deadZoneDeg = 2.5;
  static const fullLockDeg = 14.0;
  static const maxNeutralDeg = 25.0;

  /// Degrees of tilt for a full turn at [sensitivity].
  static double fullLockAt(double sensitivity) => fullLockDeg / sensitivity;

  double _convention = 1;
  double value = 0;

  /// The tilt (degrees) treated as straight ahead.
  double neutral = 0;

  /// Latest tilt in degrees relative to [neutral].
  double angleDeg = 0;

  double _raw = 0;

  /// Take the current tilt as straight ahead.
  void recenter() => neutral = _raw.clamp(-maxNeutralDeg, maxNeutralDeg);

  double update({
    required double x,
    required double y,
    required double z,
    required double angle,
    required bool invert,
    required double sensitivity,
    required double dt,
    bool calibrate = false,
  }) {
    if (z > 3) _convention = 1;
    if (z < -3) _convention = -1;

    final g = math.sqrt(x * x + y * y + z * z);
    if (g < 1) return value; // no sensor data yet

    final a = angle.round();
    double side; // gravity along the screen's left-right axis
    double down; // gravity along the screen's up-down axis
    if (a == 90) {
      side = y;
      down = x;
    } else if (a == -90 || a == 270) {
      side = -y;
      down = x;
    } else {
      side = -x; // portrait fallback
      down = y;
    }
    side *= _convention;
    if (invert) side = -side;

    // Steering-wheel angle in the screen plane; falls back to plain edge
    // tilt when the phone lies flat (then the screen plane has no "down").
    final wheel = math.atan2(side, down.abs());
    final edge = math.asin((side / g).clamp(-1.0, 1.0));
    final w = ((down.abs() / g - 0.25) / 0.25).clamp(0.0, 1.0);
    _raw = (w * wheel + (1 - w) * edge) * 180 / math.pi;

    if (calibrate) {
      neutral += (_raw - neutral) * math.min(1.0, dt * 3);
      neutral = neutral.clamp(-maxNeutralDeg, maxNeutralDeg);
    }
    angleDeg = _raw - neutral;

    final full = fullLockAt(sensitivity);
    final mag = ((angleDeg.abs() - deadZoneDeg) / (full - deadZoneDeg)).clamp(0.0, 1.0);
    final target = angleDeg.sign * math.pow(mag, 1.5).toDouble();
    value += (target - value) * math.min(1.0, dt * 12);
    return value;
  }
}
