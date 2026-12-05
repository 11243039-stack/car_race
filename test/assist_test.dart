import 'package:car_race/data/cars.dart';
import 'package:car_race/data/tracks.dart';
import 'package:car_race/game/track_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sim_test.dart' show buildSim;

double offRoad(bool assist) {
  final sim = buildSim(tracks[0], carById('truck'))
    ..autopilot = false
    ..steerAssist = assist;
  final p = sim.player;
  const h = 1 / 120;
  var t = 0.0;
  while (!sim.started) {
    sim.step(h);
  }
  // Drive straight 1s, quick left dodge 0.35s, then hold the phone level.
  for (; t < 2.6; t += h) {
    p.steer = (t > 1.0 && t < 1.35) ? -0.6 : 0.0;
    sim.step(h);
  }
  final road = sim.track.headingAt((p.idx + 4) % sim.track.center.length);
  return wrapAngle(road - p.heading).abs();
}

void main() {
  test('assist straightens the car after a quick dodge', () {
    final withAssist = offRoad(true), without = offRoad(false);
    // ignore: avoid_print
    print('heading error after dodge: assist=${withAssist.toStringAsFixed(2)} rad, none=${without.toStringAsFixed(2)} rad');
    expect(withAssist, lessThan(0.12));
    expect(withAssist, lessThan(without));
  });
}
