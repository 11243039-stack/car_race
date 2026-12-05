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

@JS('sfx.setEngine')
external void _setEngine(String name);

@JS('sfx.preview')
external void _preview(String name);

@JS('sfx.setMusic')
external void _setMusic(bool on);

@JS('sfx.musicVolume')
external void _musicVolume(double v);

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

  /// Engine voices the player can pick in Settings ('auto' = per car).
  static const engineChoices = ['auto', 'truck', 'sport', 'race', 'electric', 'retro'];

  /// The voice to use for [choice] when driving [carId].
  static String resolveEngine(String choice, String carId) {
    if (choice != 'auto' && engineChoices.contains(choice)) return choice;
    switch (carId) {
      case 'truck':
        return 'truck';
      case 'apex':
        return 'race';
      default:
        return 'sport';
    }
  }

  static void setEngine(String name) => _safe(() => _setEngine(name));

  /// Background music on/off (starts on the first tap).
  static void setMusic(bool on) => _safe(() => _setMusic(on));

  static const menuMusic = 0.5;
  static const raceMusic = 0.28;

  /// Music volume 0..1 (fades).
  static void musicVolume(double v) => _safe(() => _musicVolume(v));

  /// Revs the given engine voice once (call from a tap).
  static void preview(String name) => _safe(() => _preview(name));

  static void _safe(void Function() f) {
    try {
      f();
    } catch (_) {}
  }
}
