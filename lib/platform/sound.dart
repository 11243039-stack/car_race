import 'dart:js_interop';

// Defined in web/index.html (window.sfx).
@JS('sfx.unlock')
external void _unlock();

@JS('sfx.engine')
external void _engine(double ratio, bool nitro, bool on);

@JS('sfx.skid')
external void _skid(double level);

@JS('sfx.play')
external void _play(String name, double volume);

@JS('sfx.stop')
external void _stop();

@JS('sfx.setMuted')
external void _setMuted(bool muted);

/// Thin wrapper over the synthesised sound effects. Every call is safe to make
/// even when audio is unavailable.
class Sound {
  /// Call from a tap: iOS only starts audio after a user gesture.
  static void unlock() => _safe(() => _unlock());

  /// Continuous engine note; [ratio] is 0..1 of top speed.
  static void engine(double ratio, {required bool nitro, required bool on}) =>
      _safe(() => _engine(ratio, nitro, on));

  /// Tire squeal level 0..1.
  static void skid(double level) => _safe(() => _skid(level));

  /// One-shot effect: beep, go, crash, nitro, pickup, lap, score, lost, finish.
  static void play(String name, [double volume = 1]) => _safe(() => _play(name, volume));

  /// Silence the engine and tire loops.
  static void stop() => _safe(() => _stop());

  static void setMuted(bool muted) => _safe(() => _setMuted(muted));

  static void _safe(void Function() f) {
    try {
      f();
    } catch (_) {}
  }
}
