import 'package:car_race/data/tracks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('medals by lap time', () {
    expect(medalFor('harbor', 21.0), Medal.gold);
    expect(medalFor('harbor', 21.5), Medal.gold);
    expect(medalFor('harbor', 24.0), Medal.silver);
    expect(medalFor('harbor', 27.9), Medal.bronze);
    expect(medalFor('harbor', 30.0), isNull);
    expect(medalFor('harbor', null), isNull);
    expect(nextMedal(null), Medal.bronze);
    expect(nextMedal(Medal.silver), Medal.gold);
    expect(nextMedal(Medal.gold), isNull);
    // Every track has times, fastest first.
    for (final t in tracks) {
      final m = medalTimes[t.id]!;
      expect(m[0] < m[1] && m[1] < m[2], isTrue, reason: t.id);
    }
  });
}
