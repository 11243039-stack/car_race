import 'package:car_race/data/profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lap records keep the fastest time and survive saving', () {
    final p = Profile();
    expect(p.recordLap('harbor', 22.5), isTrue);
    expect(p.recordLap('harbor', 23.0), isFalse);
    expect(p.recordLap('harbor', 21.9), isTrue);
    expect(p.recordLap('harbor', null), isFalse);
    final back = Profile.fromJsonString(p.toJsonString());
    expect(back.bestLaps['harbor'], 21.9);
    expect(Profile.fromJsonString('{"money": 5}').bestLaps, isEmpty);
  });
}
