import 'dart:convert';

import 'cars.dart';

/// Player progress, saved to the browser between visits.
class Profile {
  int money = 300;
  Set<String> owned = {'truck'};
  String selected = 'truck';
  Map<String, Map<Upgrade, int>> upgrades = {};

  /// Best Championship finish per class ('c', 'b'); missing = never finished.
  Map<String, int> bestChampionship = {};

  /// Best lap time (seconds) per track id.
  Map<String, double> bestLaps = {};

  /// Saves [lap] if it beats the record for [trackId]. True = new record.
  bool recordLap(String trackId, double? lap) {
    if (lap == null) return false;
    final old = bestLaps[trackId];
    if (old != null && old <= lap) return false;
    bestLaps[trackId] = lap;
    return true;
  }
  Set<String> seenStory = {};
  bool invertSteer = false;

  /// Steer by tilting the phone (the designed control, on by default).
  bool tiltControl = true;

  /// Show on-screen ◀ ▶ steering buttons (off by default; Settings).
  bool buttonControl = false;

  /// Camera turning: 'track' (default), 'car' or 'fixed'.
  String cameraMode = 'track';

  /// Car eases back to the road direction when the phone is level.
  bool steerAssist = true;

  /// Shake the phone to fire Nitro.
  bool shakeNitro = true;

  /// While turning, flick the top edge toward you to start a drift.
  bool flickDrift = true;

  /// Garage showroom turns with the compass.
  bool compassGarage = true;
  /// The player's own driver name ('' = not chosen yet).
  String driverName = '';

  /// Name shown in standings and story.
  String get displayName => driverName.trim().isEmpty ? 'Driver' : driverName.trim();

  bool soundOn = true;
  bool musicOn = true;
  String engineSound = 'auto';
  double sensitivity = 1.0;

  CarSpec get selectedCar => carById(selected);

  Map<Upgrade, int> levelsFor(String carId) => upgrades.putIfAbsent(carId, () => {});

  bool isUnlocked(CarSpec car) {
    if (car.carClass == CarClass.b) {
      final best = bestChampionship['c'];
      return best != null && best <= 2;
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
        'money': money,
        'owned': owned.toList(),
        'selected': selected,
        'upgrades': upgrades.map((car, lv) => MapEntry(car, lv.map((u, v) => MapEntry(u.name, v)))),
        'bestChampionship': bestChampionship,
        'bestLaps': bestLaps,
        'seenStory': seenStory.toList(),
        'invertSteer': invertSteer,
        'controlsVersion': 2,
        'tiltControl': tiltControl,
        'buttonControl': buttonControl,
        'cameraMode': cameraMode,
        'steerAssist': steerAssist,
        'shakeNitro': shakeNitro,
        'flickDrift': flickDrift,
        'compassGarage': compassGarage,
        'driverName': driverName,
        'soundOn': soundOn,
        'musicOn': musicOn,
        'engineSound': engineSound,
        'sensitivity': sensitivity,
      };

  static Profile fromJsonString(String? s) {
    final p = Profile();
    if (s == null || s.isEmpty) return p;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      p.money = (j['money'] as num?)?.toInt() ?? p.money;
      p.owned = {...((j['owned'] as List?)?.cast<String>() ?? ['truck'])};
      p.selected = j['selected'] as String? ?? 'truck';
      final up = j['upgrades'] as Map<String, dynamic>? ?? {};
      p.upgrades = up.map((car, lv) => MapEntry(
            car,
            {
              for (final e in (lv as Map<String, dynamic>).entries)
                Upgrade.values.byName(e.key): (e.value as num).toInt(),
            },
          ));
      p.bestChampionship = ((j['bestChampionship'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, (v as num).toInt()));
      p.bestLaps = ((j['bestLaps'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, (v as num).toDouble()));
      p.seenStory = {...((j['seenStory'] as List?)?.cast<String>() ?? [])};
      p.invertSteer = j['invertSteer'] as bool? ?? false;
      // Version 2 made tilt the default and retuned sensitivity, so older
      // saves take the new control defaults.
      final v2 = ((j['controlsVersion'] as num?) ?? 1) >= 2;
      p.tiltControl = v2 ? j['tiltControl'] as bool? ?? true : true;
      p.buttonControl = v2 ? j['buttonControl'] as bool? ?? false : false;
      p.cameraMode = j['cameraMode'] as String? ?? 'track';
      p.steerAssist = j['steerAssist'] as bool? ?? true;
      p.shakeNitro = j['shakeNitro'] as bool? ?? true;
      p.flickDrift = j['flickDrift'] as bool? ?? true;
      p.compassGarage = j['compassGarage'] as bool? ?? true;
      p.driverName = j['driverName'] as String? ?? '';
      p.soundOn = j['soundOn'] as bool? ?? true;
      p.musicOn = j['musicOn'] as bool? ?? true;
      p.engineSound = j['engineSound'] as String? ?? 'auto';
      p.sensitivity = v2 ? (j['sensitivity'] as num?)?.toDouble() ?? 1.0 : 1.0;
    } catch (_) {
      return Profile();
    }
    return p;
  }

  String toJsonString() => jsonEncode(toJson());
}
