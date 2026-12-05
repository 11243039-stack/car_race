import 'data/profile.dart';
import 'platform/browser.dart';

/// Global game state: the saved player profile.
class Game {
  static const _key = 'circuit_rush_profile_v1';
  static Profile profile = Profile();

  static void load() => profile = Profile.fromJsonString(Browser.load(_key));
  static void save() => Browser.save(_key, profile.toJsonString());

  static void reset() {
    final keepInvert = profile.invertSteer;
    final keepSens = profile.sensitivity;
    final keepTilt = profile.tiltControl;
    final keepSound = profile.soundOn;
    final keepEngine = profile.engineSound;
    profile = Profile()
      ..invertSteer = keepInvert
      ..sensitivity = keepSens
      ..tiltControl = keepTilt
      ..soundOn = keepSound
      ..engineSound = keepEngine;
    save();
  }
}
