import 'dart:math' as math;
import 'dart:ui';

import '../data/tracks.dart';
import 'race_sim.dart';

enum _Kind { smoke, dust, flame, spark }

class _Particle {
  _Particle(this.kind, this.pos, this.vel, this.life, this.size, this.color) : maxLife = life;
  final _Kind kind;
  Offset pos;
  Offset vel;
  double life;
  final double maxLife;
  double size;
  final Color color;
}

/// Visual-only particles: tire smoke, sand dust, nitro flames, crash sparks.
class Effects {
  final _items = <_Particle>[];
  final _rnd = math.Random(7);
  static const _cap = 420;

  void update(double dt, RaceSim sim) {
    if (dt <= 0) return;
    final sand = sim.surface == Surface.sand;
    for (final car in sim.cars) {
      final fwd = Offset(math.cos(car.heading), math.sin(car.heading));
      final right = Offset(-fwd.dy, fwd.dx);
      final rear = car.pos - fwd * (car.stats.length * 0.38);
      final sliding = (car.drifting || car.slip > 0.33) && car.speed > 90;
      if (sliding) {
        for (final side in [-1.0, 1.0]) {
          if (_rnd.nextDouble() < 0.7) {
            _add(_Particle(
              sand ? _Kind.dust : _Kind.smoke,
              rear + right * (side * car.stats.width * 0.4),
              car.vel * 0.15 + _jitter(25),
              0.7 + _rnd.nextDouble() * 0.5,
              8 + _rnd.nextDouble() * 6,
              sand ? const Color(0xFFE9C98F) : const Color(0xFFEDEDED),
            ));
          }
        }
      } else if (sand && car.speed > 220 && _rnd.nextDouble() < 0.25) {
        _add(_Particle(_Kind.dust, rear, car.vel * 0.1 + _jitter(20), 0.6, 6, const Color(0xFFE9C98F)));
      }
      if (car.nitroActive) {
        for (var k = 0; k < 2; k++) {
          _add(_Particle(
            _Kind.flame,
            car.pos - fwd * (car.stats.length * 0.55) + _jitter(3),
            car.vel * 0.55 - fwd * (120 + _rnd.nextDouble() * 80) + _jitter(30),
            0.18 + _rnd.nextDouble() * 0.12,
            7 + _rnd.nextDouble() * 4,
            const Color(0xFF4FD8FF),
          ));
        }
      }
    }
    for (final at in sim.impacts) {
      for (var k = 0; k < 14; k++) {
        final a = _rnd.nextDouble() * math.pi * 2;
        final sp = 150 + _rnd.nextDouble() * 260;
        _add(_Particle(_Kind.spark, at, Offset(math.cos(a), math.sin(a)) * sp, 0.25 + _rnd.nextDouble() * 0.25, 2,
            k.isEven ? const Color(0xFFFFE066) : const Color(0xFFFF9F1C)));
      }
      _add(_Particle(_Kind.smoke, at, _jitter(20), 0.6, 14, const Color(0xFFBDBDBD)));
    }
    sim.impacts.clear();

    for (final p in _items) {
      p.life -= dt;
      p.pos += p.vel * dt;
      switch (p.kind) {
        case _Kind.smoke:
        case _Kind.dust:
          p.vel *= math.max(0, 1 - 2.5 * dt);
          p.size += 26 * dt;
        case _Kind.flame:
          p.size = math.max(1, p.size - 20 * dt);
        case _Kind.spark:
          p.vel *= math.max(0, 1 - 3 * dt);
      }
    }
    _items.removeWhere((p) => p.life <= 0);
  }

  Offset _jitter(double r) => Offset((_rnd.nextDouble() - 0.5) * 2 * r, (_rnd.nextDouble() - 0.5) * 2 * r);

  void _add(_Particle p) {
    if (_items.length >= _cap) _items.removeAt(0);
    _items.add(p);
  }

  /// Smoke, dust and flames go under the cars.
  void paintBelow(Canvas canvas) {
    final paint = Paint();
    for (final p in _items) {
      final t = (p.life / p.maxLife).clamp(0.0, 1.0);
      switch (p.kind) {
        case _Kind.smoke:
        case _Kind.dust:
          paint.color = p.color.withValues(alpha: 0.42 * t);
          canvas.drawCircle(p.pos, p.size, paint);
        case _Kind.flame:
          paint.color = Color.lerp(const Color(0xFF1B6CFF), const Color(0xFFFFFFFF), t)!.withValues(alpha: 0.85 * t + 0.1);
          canvas.drawCircle(p.pos, p.size, paint);
        case _Kind.spark:
          break;
      }
    }
  }

  /// Sparks fly over the cars.
  void paintAbove(Canvas canvas) {
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final p in _items) {
      if (p.kind != _Kind.spark) continue;
      final t = (p.life / p.maxLife).clamp(0.0, 1.0);
      paint.color = p.color.withValues(alpha: t);
      canvas.drawLine(p.pos, p.pos - p.vel * 0.04, paint);
    }
  }
}
