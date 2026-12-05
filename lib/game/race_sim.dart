import 'dart:math' as math;
import 'dart:ui';

import '../data/cars.dart';
import '../data/tracks.dart';
import 'track_geometry.dart';

class Pickup {
  Pickup(this.pos);
  final Offset pos;
  double respawn = 0;
  bool get active => respawn <= 0;
}

class Skid {
  Skid(this.a, this.b);
  final Offset a;
  final Offset b;
}

/// A short message for the HUD, e.g. "+420 DRIFT x3".
class RaceEvent {
  RaceEvent(this.text, this.time, {this.color = const Color(0xFFFFFFFF)});
  final String text;
  final double time;
  final Color color;
}

class RaceCar {
  RaceCar({
    required this.name,
    required this.stats,
    this.isPlayer = false,
    this.aiSkill = 1,
    this.laneBias = 0,
    this.isChampion = false,
  });

  final String name;
  final CarStats stats;
  final bool isPlayer;
  final double aiSkill;
  final double laneBias;
  final bool isChampion;

  Color get color => stats.spec.color;
  Color get accent => stats.spec.accent;
  bool get allowDrift => isPlayer;

  Offset pos = Offset.zero;
  double heading = 0;
  Offset vel = Offset.zero;
  double slip = 0;
  double speedMul = 1;

  int idx = 0;
  int lastIdx = 0;
  double progress = 0;
  int lapsDone = 0;
  double lapStart = 0;
  double? bestLap;
  bool finished = false;
  double finishTime = 0;

  // Input for this frame.
  double steer = 0;
  bool brake = false;
  bool nitroRequest = false;

  // Drift and nitro state.
  bool drifting = false;
  double driftChunk = 0;
  double driftTime = 0;
  int combo = 1;
  double comboTimer = 0;
  double driftTotal = 0;
  double nitro = 0;
  bool nitroActive = false;

  double stuckTime = 0;
  double wrongWayTime = 0;
  Offset? _skidL;
  Offset? _skidR;
  double _skidClock = 0;

  double get speed => vel.distance;
  double get radius => (stats.width + stats.length) * 0.25;
}

class RaceSim {
  RaceSim({required this.track, required this.laps, required this.cars}) {
    _placeGrid();
    _placePickups();
  }

  final TrackGeometry track;
  final int laps;
  final List<RaceCar> cars;

  static const playerSteerBoost = 1.0;

  late final RaceCar player = cars.firstWhere((c) => c.isPlayer);

  double countdown = 3.0;
  double time = 0;
  bool finished = false;
  double shake = 0;

  /// Let the AI drive the player's car too (used by tests).
  bool autopilot = false;

  /// Player steering assist: with the phone level the car eases back to the
  /// road direction, so a small dodge does not leave it pointing sideways.
  bool steerAssist = false;
  final pickups = <Pickup>[];
  final skids = <Skid>[];
  final events = <RaceEvent>[];

  /// Crash points since the last frame, for spark effects (drained by the UI).
  final impacts = <Offset>[];

  bool get started => countdown <= 0;
  Surface get surface => track.def.surface;

  void _placeGrid() {
    final n = track.n;
    for (var k = 0; k < cars.length; k++) {
      final row = k ~/ 2;
      final col = k % 2;
      final back = ((row + 1) * 80 / track.spacing).round();
      final i = (n - back) % n;
      final lateral = (col == 0 ? -1 : 1) * track.halfWidth * 0.42;
      final car = cars[k];
      car.pos = track.center[i] + track.normal[i] * lateral;
      car.heading = track.headingAt(i);
      car.idx = i;
      car.lastIdx = i;
      car.progress = -back.toDouble();
      car.nitro = car.stats.nitroCapacity * 0.3;
    }
  }

  void _placePickups() {
    const lanes = [-0.45, 0.0, 0.45];
    for (var k = 1; k <= 6; k++) {
      final i = (k * track.n / 7).round() % track.n;
      pickups.add(Pickup(track.center[i] + track.normal[i] * (lanes[k % 3] * track.halfWidth)));
    }
  }

  /// Total events ever raised (the list itself only keeps the latest few).
  int eventCount = 0;

  void _event(String text, {Color color = const Color(0xFFFFFFFF)}) {
    eventCount++;
    events.add(RaceEvent(text, time, color: color));
    if (events.length > 6) events.removeAt(0);
  }

  /// Advances the race by [dt] seconds.
  void step(double dt) {
    if (finished) return;
    var remaining = dt.clamp(0.0, 0.05);
    while (remaining > 1e-6) {
      final h = math.min(remaining, 1 / 120);
      _step(h);
      remaining -= h;
    }
    if (shake > 0) shake = math.max(0, shake - dt * 30);
  }

  void _step(double h) {
    if (countdown > 0) {
      countdown -= h;
      if (countdown <= 0) {
        for (final c in cars) {
          c.lapStart = 0;
        }
      }
      return;
    }
    time += h;
    for (final car in cars) {
      if (!car.isPlayer || autopilot) _ai(car, h);
      _physics(car, h);
      _walls(car, h);
      _progress(car);
      _pickups(car);
      _recover(car, h);
    }
    _collisions();
    for (final p in pickups) {
      if (p.respawn > 0) p.respawn -= h;
    }
    if (player.finished) {
      if (player.drifting) _endDrift(player);
      finished = true;
    }
  }

  void _physics(RaceCar car, double h) {
    final s = car.stats;
    final fwd = Offset(math.cos(car.heading), math.sin(car.heading));
    final right = Offset(-fwd.dy, fwd.dx);
    var vf = dot(car.vel, fwd);
    var vl = dot(car.vel, right);

    // Nitro.
    if (car.nitroRequest && !car.nitroActive && car.nitro > 0.15 * s.nitroCapacity) {
      car.nitroActive = true;
      if (car.isPlayer) _event('NITRO!', color: const Color(0xFF4FD8FF));
    }
    car.nitroRequest = false;
    if (car.nitroActive) {
      car.nitro -= h;
      if (car.nitro <= 0) {
        car.nitro = 0;
        car.nitroActive = false;
      }
    }

    final top = s.maxSpeed * car.speedMul * surface.speed;
    final cap = top * (car.nitroActive ? s.nitroBoost : 1);
    var accelRate = s.accel * car.speedMul / s.maxSpeed;
    if (car.nitroActive) accelRate *= 2.5;

    // One button: brake when going straight, drift when turning.
    if (!car.drifting &&
        car.allowDrift &&
        car.brake &&
        car.steer.abs() > 0.25 &&
        vf > 140) {
      car.drifting = true;
      car.driftChunk = 0;
      car.driftTime = 0;
    }
    if (car.drifting && (!car.brake || vf < 90)) _endDrift(car);

    if (car.brake && !car.drifting) {
      vf = math.max(0, vf - 520 * h);
    } else {
      vf += (cap - vf) * accelRate * h;
    }
    if (car.drifting) vf -= 35 * h;

    final speedFactor = (vf.abs() / 140).clamp(0.35, 1.0);
    final highSpeedDamp = 1 - 0.4 * (vf / s.maxSpeed).clamp(0.0, 1.2);
    var turn = car.steer * s.turnRate * speedFactor * highSpeedDamp;
    if (car.drifting) turn *= 1.45;
    // Player steering is a bit sharper than the AI's (whose corner speed is
    // tuned from turnRate), so the car answers the tilt quickly.
    if (car.isPlayer && !autopilot) {
      turn *= playerSteerBoost;
      if (steerAssist && !car.drifting && vf > 40) {
        final road = track.headingAt((car.idx + 4) % track.center.length);
        final off = wrapAngle(road - car.heading);
        final free = math.pow(1 - car.steer.abs(), 1.5).toDouble();
        turn += (off * 4.5).clamp(-1.0, 1.0) * free;
      }
    }
    car.heading = wrapAngle(car.heading + turn * h);

    final g = car.drifting
        ? s.driftGrip * (0.5 + 0.5 * surface.grip)
        : s.grip * surface.grip;
    vl *= math.exp(-g * h);

    car.vel = fwd * vf + right * vl;
    car.pos += car.vel * h;
    car.slip = math.atan2(vl.abs(), math.max(vf.abs(), 1));

    if (car.drifting) {
      car.driftTime += h;
      final deg = car.slip * 180 / math.pi;
      if (deg > 7) {
        final pts = deg.clamp(0.0, 50.0) * car.speed / 100 * 2.2 * s.driftScore * h;
        car.driftChunk += pts;
        car.nitro = math.min(s.nitroCapacity, car.nitro + pts * 0.0035 * s.nitroCharge);
      }
    } else if (car.comboTimer > 0) {
      car.comboTimer -= h;
      if (car.comboTimer <= 0) car.combo = 1;
    }

    // Tire marks while sliding.
    final sliding = car.drifting || car.slip > 0.3;
    car._skidClock += h;
    if (sliding && car.speed > 60) {
      if (car._skidClock > 0.03) {
        car._skidClock = 0;
        final rear = car.pos - fwd * (s.length * 0.32);
        final l = rear - right * (s.width * 0.38);
        final r = rear + right * (s.width * 0.38);
        if (car._skidL != null) {
          skids.add(Skid(car._skidL!, l));
          skids.add(Skid(car._skidR!, r));
          if (skids.length > 900) skids.removeRange(0, 100);
        }
        car._skidL = l;
        car._skidR = r;
      }
    } else {
      car._skidL = null;
      car._skidR = null;
    }
  }

  void _endDrift(RaceCar car) {
    car.drifting = false;
    if (car.driftChunk > 1) {
      final gained = (car.driftChunk * car.combo).round();
      car.driftTotal += gained;
      if (car.isPlayer) {
        _event('+$gained DRIFT${car.combo > 1 ? '  x${car.combo}' : ''}',
            color: const Color(0xFFFFC94D));
      }
      if (car.driftTime > 0.8) car.combo = math.min(car.combo + 1, 5);
      car.comboTimer = 3.5;
    }
    car.driftChunk = 0;
    car.driftTime = 0;
  }

  void _crash(RaceCar car, double impact, [Offset? at]) {
    if (impacts.length < 20) impacts.add(at ?? car.pos);
    if (!car.isPlayer) return;
    shake = math.max(shake, 4 + impact * 10);
    if (car.drifting || car.combo > 1 || car.driftChunk > 1) {
      if (car.combo > 1 || car.driftChunk > 50) {
        _event('COMBO LOST', color: const Color(0xFFFF6B6B));
      }
      car.drifting = false;
      car.driftChunk = 0;
      car.driftTime = 0;
      car.combo = 1;
      car.comboTimer = 0;
    }
  }

  void _walls(RaceCar car, double h) {
    car.idx = track.nearest(car.pos, car.idx);
    final c = track.center[car.idx];
    final nrm = track.normal[car.idx];
    final d = dot(car.pos - c, nrm);
    final limit = track.halfWidth - car.stats.width * 0.5 - 2;
    if (d.abs() <= limit) return;
    final sign = d.sign;
    car.pos -= nrm * (sign * (d.abs() - limit));
    final vn = dot(car.vel, nrm) * sign; // speed into the wall
    if (vn > 0) {
      car.vel -= nrm * (sign * vn * 1.4);
      final impact = (vn / 250).clamp(0.0, 1.0);
      car.vel *= 1 - 0.55 * (1 - car.stats.durability) * impact - 0.06 * impact;
      if (vn > 45) _crash(car, impact, car.pos + nrm * (sign * car.stats.width * 0.5));
    }
    // Scraping along the barrier slows the car.
    car.vel *= 1 - 1.2 * h;
  }

  void _progress(RaceCar car) {
    final n = track.n;
    var delta = car.idx - car.lastIdx;
    if (delta < -n / 2) delta += n;
    if (delta > n / 2) delta -= n;
    car.progress += delta;
    car.lastIdx = car.idx;

    final lapsNow = (car.progress / n).floor();
    if (lapsNow > car.lapsDone && lapsNow >= 1) {
      final lapTime = time - car.lapStart;
      car.lapStart = time;
      car.lapsDone = lapsNow;
      if (car.bestLap == null || lapTime < car.bestLap!) car.bestLap = lapTime;
      if (car.isPlayer && lapsNow < laps) {
        _event(lapsNow == laps - 1 ? 'FINAL LAP' : 'LAP ${lapsNow + 1}',
            color: const Color(0xFF7CFF8A));
      }
    }
    if (!car.finished && car.progress >= laps * n) {
      car.finished = true;
      car.finishTime = time;
    }
  }

  void _pickups(RaceCar car) {
    for (final p in pickups) {
      if (!p.active) continue;
      final r = car.radius + 20;
      if ((p.pos - car.pos).distanceSquared < r * r) {
        p.respawn = 7;
        car.nitro = math.min(car.stats.nitroCapacity, car.nitro + car.stats.nitroCapacity * 0.4);
        if (car.isPlayer) _event('+NITRO', color: const Color(0xFF4FD8FF));
      }
    }
  }

  void _recover(RaceCar car, double h) {
    final fwd = Offset(math.cos(car.heading), math.sin(car.heading));
    final along = dot(fwd, track.tangent[car.idx]);
    car.stuckTime = car.speed < 30 ? car.stuckTime + h : 0;
    car.wrongWayTime = (along < -0.3 && car.speed > 40) ? car.wrongWayTime + h : 0;
    if (car.isPlayer && car.wrongWayTime > 1.0 && car.wrongWayTime - h <= 1.0) {
      _event('WRONG WAY', color: const Color(0xFFFF6B6B));
    }
    if (car.stuckTime > 2.0 || car.wrongWayTime > 3.0) {
      final i = car.idx;
      car.pos = track.center[i] + track.normal[i] * (car.laneBias * track.halfWidth * 0.3);
      car.heading = track.headingAt(i);
      car.vel = track.tangent[i] * 80;
      car.stuckTime = 0;
      car.wrongWayTime = 0;
      car.drifting = false;
    }
  }

  void _collisions() {
    for (var i = 0; i < cars.length; i++) {
      for (var j = i + 1; j < cars.length; j++) {
        final a = cars[i];
        final b = cars[j];
        final d = b.pos - a.pos;
        final dist = d.distance;
        final minD = a.radius + b.radius;
        if (dist >= minD || dist < 0.01) continue;
        final nrm = d / dist;
        final ma = a.stats.mass;
        final mb = b.stats.mass;
        final overlap = minD - dist;
        a.pos -= nrm * (overlap * mb / (ma + mb));
        b.pos += nrm * (overlap * ma / (ma + mb));
        final rel = dot(b.vel - a.vel, nrm);
        if (rel < 0) {
          final j = -(1 + 0.3) * rel / (1 / ma + 1 / mb);
          a.vel -= nrm * (j / ma);
          b.vel += nrm * (j / mb);
          final impact = (rel.abs() / 220).clamp(0.0, 1.0);
          a.vel *= 1 - 0.2 * (1 - a.stats.durability) * impact;
          b.vel *= 1 - 0.2 * (1 - b.stats.durability) * impact;
          if (rel.abs() > 80) {
            final mid = (a.pos + b.pos) / 2;
            _crash(a, impact, mid);
            _crash(b, impact, mid);
          }
        }
      }
    }
  }

  void _ai(RaceCar car, double h) {
    final n = track.n;
    final speed = math.max(car.speed, 50.0);
    final ahead = ((70 + speed * 0.42) / track.spacing).round();
    final ti = (car.idx + ahead) % n;
    final maxOff = track.halfWidth * 0.62;
    final offset =
        (track.racingOffset[ti] + car.laneBias * track.halfWidth * 0.35).clamp(-maxOff, maxOff);
    final target = track.center[ti] + track.normal[ti] * offset;
    final desired = math.atan2(target.dy - car.pos.dy, target.dx - car.pos.dx);
    car.steer = (wrapAngle(desired - car.heading) * 2.8).clamp(-1.0, 1.0);

    final look = (speed * 0.9 / track.spacing).round() + 6;
    var maxCurv = 0.0;
    for (var k = 0; k < look; k += 2) {
      maxCurv = math.max(maxCurv, track.curvature[(car.idx + k) % n].abs());
    }
    final grip = surface.grip;
    var vLimit = double.infinity;
    if (maxCurv > 1e-4) {
      final r = 1 / maxCurv;
      vLimit = math.min(
        math.sqrt(1300 * (0.6 + 0.4 * grip) * car.aiSkill * r),
        car.stats.turnRate * 0.8 * r,
      );
    }

    // Mild rubber-banding keeps races close; the champion never eases off.
    var band = 1.0;
    if (!car.isChampion) {
      // Ahead of the player: ease off up to 10%. Behind: catch up up to 3%.
      final lead = ((car.progress - player.progress) / n / 0.25).clamp(-1.0, 1.0);
      band = lead > 0 ? 1 - 0.10 * lead : 1 - 0.03 * lead;
    }
    car.speedMul = car.aiSkill * band;
    car.brake = car.speed > vLimit + 25;

    final s = car.stats;
    car.nitro = math.min(s.nitroCapacity, car.nitro + 0.07 * s.nitroCharge * h);
    if (!car.nitroActive && car.nitro >= s.nitroCapacity * 0.7 && maxCurv < 1 / 1400) {
      car.nitroRequest = true;
    }
  }

  /// Current order: finished cars by time, then by distance covered.
  List<RaceCar> standings() {
    final list = [...cars];
    list.sort((a, b) {
      if (a.finished && b.finished) return a.finishTime.compareTo(b.finishTime);
      if (a.finished) return -1;
      if (b.finished) return 1;
      return b.progress.compareTo(a.progress);
    });
    return list;
  }

  int positionOf(RaceCar car) => standings().indexOf(car) + 1;

  int currentLap(RaceCar car) => ((car.progress / track.n).floor() + 1).clamp(1, laps);
}
