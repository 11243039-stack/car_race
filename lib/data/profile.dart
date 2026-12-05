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
  Set<String> seenStory = {};
  bool invertSteer = false;

  /// false = on-screen ◀ ▶ buttons (default), true = tilt the phone.
  bool tiltControl = false;
  bool soundOn = true;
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
        'seenStory': seenStory.toList(),
        'invertSteer': invertSteer,
        'tiltControl': tiltControl,
        'soundOn': soundOn,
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
      p.seenStory = {...((j['seenStory'] as List?)?.cast<String>() ?? [])};
      p.invertSteer = j['invertSteer'] as bool? ?? false;
      p.tiltControl = j['tiltControl'] as bool? ?? false;
      p.soundOn = j['soundOn'] as bool? ?? true;
      p.engineSound = j['engineSound'] as String? ?? 'auto';
      p.sensitivity = (j['sensitivity'] as num?)?.toDouble() ?? 1.0;
    } catch (_) {
      return Profile();
    }
    return p;
  }

  String toJsonString() => jsonEncode(toJson());
}
