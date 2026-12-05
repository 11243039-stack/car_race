import 'dart:math' as math;

import 'package:car_race/data/cars.dart';
import 'package:car_race/data/tracks.dart';
import 'package:car_race/game/race_sim.dart';
import 'package:car_race/game/track_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

RaceSim buildSim(TrackDef def, CarSpec playerSpec) {
  final geo = TrackGeometry(def);
  final ais = aiFor(playerSpec.carClass);
  final cars = <RaceCar>[
    for (var i = 0; i < ais.length; i++)
      RaceCar(
        name: ais[i].name,
        stats: computeStats(ais[i].spec),
        aiSkill: ais[i].skill,
        laneBias: [-0.6, 0.6, 0.0][i],
        isChampion: ais[i].champion,
      ),
    RaceCar(name: 'You', stats: computeStats(playerSpec), isPlayer: true),
  ];
  return RaceSim(track: geo, laps: 2, cars: cars)..autopilot = true;
}

void main() {
  for (final def in tracks) {
    test('${def.name} geometry is sane', () {
      final geo = TrackGeometry(def);
      final maxCurv = geo.curvature.map((c) => c.abs()).reduce(math.max);
      final minRadius = 1 / maxCurv;
      // ignore: avoid_print
      print('${def.name}: length=${geo.length.round()} samples=${geo.n} '
          'minRadius=${minRadius.round()}');
      expect(minRadius, greaterThan(def.halfWidth * 1.3));
      // No two far-apart parts of the track overlap.
      final n = geo.n;
      final gap = def.halfWidth * 2 + 60;
      for (var i = 0; i < n; i += 2) {
        for (var j = i + 1; j < n; j += 2) {
          final along = math.min(j - i, n - (j - i)) * geo.spacing;
          if (along < gap * 2.5) continue;
          final d = (geo.center[i] - geo.center[j]).distance;
          expect(d, greaterThan(gap), reason: 'samples $i and $j too close');
        }
      }
    });

    for (final spec in [truck, apex]) {
      test('${def.name}: every car finishes 2 laps (${spec.name})', () {
        final sim = buildSim(def, spec);
        var t = 0.0;
        var wallHits = 0;
        while (!sim.cars.every((c) => c.finished) && t < 300) {
          final before = sim.cars.map((c) => c.speed).toList();
          sim.step(1 / 60);
          t += 1 / 60;
          for (var k = 0; k < sim.cars.length; k++) {
            if (before[k] - sim.cars[k].speed > 60) wallHits++;
          }
          if (sim.finished) sim.finished = false; // keep going for the AIs
        }
        for (final c in sim.cars) {
          // ignore: avoid_print
          print('  ${c.name.padRight(13)} finished=${c.finished} '
              'time=${c.finishTime.toStringAsFixed(1)} best=${c.bestLap?.toStringAsFixed(1)}');
        }
        // ignore: avoid_print
        print('  hard impacts: $wallHits');
        expect(sim.cars.every((c) => c.finished), isTrue);
      });
    }
  }
}
