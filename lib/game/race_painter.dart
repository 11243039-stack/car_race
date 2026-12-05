import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../data/cars.dart';
import '../data/tracks.dart';
import 'effects.dart';
import 'race_sim.dart';
import 'track_geometry.dart';

class RaceCamera {
  Offset pos = Offset.zero;
  double angle = 0;
  double zoom = 1;

  /// How the view turns: 'track' follows the road direction slowly (does not
  /// spin when the car slides or wobbles), 'car' turns with the car,
  /// 'fixed' never turns (map view).
  String mode = 'car';
  TrackGeometry? track;

  double _target(RaceCar car) {
    final t = track;
    if (mode == 'fixed') return -math.pi / 2;
    if (mode != 'track' || t == null) return car.heading;
    // Average road direction over the next ~100 units.
    var dx = 0.0, dy = 0.0;
    final n = t.tangent.length;
    for (var k = 0; k < 14; k++) {
      final v = t.tangent[(car.idx + k) % n];
      dx += v.dx;
      dy += v.dy;
    }
    return math.atan2(dy, dx);
  }

  void follow(RaceCar car, double dt, {bool snap = false}) {
    final target = _target(car);
    if (snap) {
      pos = car.pos;
      angle = target;
      return;
    }
    pos = car.pos;
    final k = math.min(1.0, dt * (mode == 'track' ? 1.8 : 4.5));
    angle = wrapAngle(angle + wrapAngle(target - angle) * k);
    final speedRatio = (car.speed / car.stats.maxSpeed).clamp(0.0, 1.4);
    final targetZoom = 1.0 - 0.18 * speedRatio;
    zoom += (targetZoom - zoom) * math.min(1.0, dt * 2);
  }
}

Color _shade(Color c, double amount) =>
    amount >= 0 ? Color.lerp(c, const Color(0xFFFFFFFF), amount)! : Color.lerp(c, const Color(0xFF000000), -amount)!;

// ------------------------------------------------------------------ Scenery

/// Where the sea is, if the track has one.
bool _inWater(TrackGeometry t, Offset p) => switch (t.def.theme.prop) {
      PropKind.container => p.dy > t.bounds.bottom + 230,
      PropKind.palm => p.dy < t.bounds.top - 250,
      PropKind.dune => false,
    };

/// Draws everything that never moves (ground, scenery, road) once.
ui.Picture buildTrackPicture(TrackGeometry t) {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final theme = t.def.theme;
  final n = t.n;
  final hw = t.halfWidth;
  final area = t.bounds.inflate(1500);
  final rnd = math.Random(t.def.id.hashCode);

  // Ground with soft patches and fine grain.
  canvas.drawRect(area, Paint()..color = theme.ground);
  final patch = Paint()..color = theme.groundDetail;
  for (var i = 0; i < 260; i++) {
    final p = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
    canvas.drawCircle(p, 20 + rnd.nextDouble() * 80, patch);
  }
  final grain = Paint()..color = _shade(theme.ground, 0.12).withValues(alpha: 0.5);
  for (var i = 0; i < 1600; i++) {
    final p = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
    canvas.drawCircle(p, 2 + rnd.nextDouble() * 3, grain);
  }

  _drawWater(canvas, t, area, rnd);

  // Props, kept clear of the road and the water.
  var placed = 0;
  var tries = 0;
  while (placed < 190 && tries < 4000) {
    tries++;
    final p = Offset(
      t.bounds.left - 600 + rnd.nextDouble() * (t.bounds.width + 1200),
      t.bounds.top - 600 + rnd.nextDouble() * (t.bounds.height + 1200),
    );
    if (_inWater(t, p)) continue;
    if (t.distanceToCenter(p) < hw + 80) continue;
    _drawProp(canvas, theme.prop, p, rnd);
    placed++;
  }
  if (theme.prop == PropKind.container) _drawCranes(canvas, t, rnd);
  if (theme.prop == PropKind.palm) _drawBeachUmbrellas(canvas, t, rnd);

  // Run-off strip.
  final centerPath = Path()..addPolygon(t.center, true);
  canvas.drawPath(
    centerPath,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (hw + 24) * 2
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(theme.ground, const Color(0xFF000000), 0.16)!,
  );

  _drawTireStacks(canvas, t);

  // Barriers: coloured blocks over a drop shadow.
  for (final side in [-1.0, 1.0]) {
    Offset at(int i) => t.center[i] + t.normal[i] * (side * (hw + 17));
    final shadow = Paint()
      ..strokeWidth = 10
      ..color = const Color(0x44000000);
    final blockA = Paint()
      ..strokeWidth = 8
      ..color = theme.barrier;
    final blockB = Paint()
      ..strokeWidth = 8
      ..color = const Color(0xFFF5F5F5);
    for (var i = 0; i < n; i += 2) {
      final a = at(i);
      final b = at((i + 2) % n);
      canvas.drawLine(a + const Offset(3, 4), b + const Offset(3, 4), shadow);
    }
    for (var i = 0; i < n; i += 2) {
      final a = at(i);
      final b = at((i + 2) % n);
      canvas.drawLine(a, b, ((i ~/ 10) % 2 == 0) ? blockA : blockB);
    }
  }

  _drawGrandstand(canvas, t, rnd);

  // Curbs on corners, white edge line elsewhere.
  final curbA = Paint()..color = theme.curbA;
  final curbB = Paint()..color = theme.curbB;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    final corner = t.curvature[i].abs() > 1 / 700;
    for (final side in [-1.0, 1.0]) {
      final inner = corner ? hw - 4 : hw - 2;
      final outer = corner ? hw + 11 : hw + 2;
      final quad = Path()
        ..moveTo(t.center[i].dx + t.normal[i].dx * side * inner, t.center[i].dy + t.normal[i].dy * side * inner)
        ..lineTo(t.center[j].dx + t.normal[j].dx * side * inner, t.center[j].dy + t.normal[j].dy * side * inner)
        ..lineTo(t.center[j].dx + t.normal[j].dx * side * outer, t.center[j].dy + t.normal[j].dy * side * outer)
        ..lineTo(t.center[i].dx + t.normal[i].dx * side * outer, t.center[i].dy + t.normal[i].dy * side * outer)
        ..close();
      canvas.drawPath(quad, corner ? (((i ~/ 3) % 2 == 0) ? curbA : curbB) : curbB);
    }
  }

  // Road surface with grain and a darker rubbered racing line.
  canvas.drawPath(
    centerPath,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (hw - 3) * 2
      ..strokeJoin = StrokeJoin.round
      ..color = theme.road,
  );
  final light = Paint()..color = _shade(theme.road, 0.18).withValues(alpha: 0.5);
  final dark = Paint()..color = _shade(theme.road, -0.25).withValues(alpha: 0.5);
  for (var k = 0; k < n * 3; k++) {
    final i = rnd.nextInt(n);
    final off = (rnd.nextDouble() - 0.5) * 2 * (hw - 8);
    canvas.drawCircle(t.center[i] + t.normal[i] * off, 1.5 + rnd.nextDouble() * 2, k.isEven ? light : dark);
  }
  final groove = Path()..addPolygon([for (var i = 0; i < n; i++) t.center[i] + t.normal[i] * t.racingOffset[i]], true);
  canvas.drawPath(
    groove,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hw * 0.55
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0x16000000),
  );
  if (t.def.surface == Surface.sand) {
    final sandy = Paint()..color = theme.groundDetail.withValues(alpha: 0.35);
    for (var i = 0; i < n; i += 6) {
      final off = (rnd.nextDouble() - 0.5) * hw * 1.6;
      canvas.drawCircle(t.center[i] + t.normal[i] * off, 10 + rnd.nextDouble() * 18, sandy);
    }
  }

  // Edge lines and dashed center line.
  final edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = theme.roadLine.withValues(alpha: 0.8);
  for (final side in [-1.0, 1.0]) {
    canvas.drawPath(Path()..addPolygon([for (var i = 0; i < n; i++) t.center[i] + t.normal[i] * (side * (hw - 10))], true), edge);
  }
  final dash = Paint()
    ..color = theme.roadLine.withValues(alpha: 0.55)
    ..strokeWidth = 4;
  for (var i = 0; i < n; i += 8) {
    canvas.drawLine(t.center[i], t.center[(i + 4) % n], dash);
  }

  _drawStartLine(canvas, t);
  return rec.endRecording();
}

void _drawWater(Canvas canvas, TrackGeometry t, Rect area, math.Random rnd) {
  final prop = t.def.theme.prop;
  if (prop == PropKind.dune) return;
  final Rect sea;
  final Rect shore;
  if (prop == PropKind.container) {
    final y = t.bounds.bottom + 230;
    sea = Rect.fromLTRB(area.left, y, area.right, area.bottom);
    shore = Rect.fromLTRB(area.left, y - 18, area.right, y);
  } else {
    final y = t.bounds.top - 250;
    sea = Rect.fromLTRB(area.left, area.top, area.right, y);
    shore = Rect.fromLTRB(area.left, y, area.right, y + 130);
  }
  canvas.drawRect(
    sea,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, sea.top),
        Offset(0, sea.bottom),
        prop == PropKind.container
            ? const [Color(0xFF2A7DB8), Color(0xFF0F3E66)]
            : const [Color(0xFF0B5E8E), Color(0xFF29A3C9)],
      ),
  );
  final wave = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round
    ..color = const Color(0x55FFFFFF);
  for (var i = 0; i < 160; i++) {
    final p = Offset(sea.left + rnd.nextDouble() * sea.width, sea.top + rnd.nextDouble() * sea.height);
    final w = 30 + rnd.nextDouble() * 50;
    canvas.drawArc(Rect.fromCenter(center: p, width: w, height: 16), math.pi * 1.1, math.pi * 0.8, false, wave);
  }
  if (prop == PropKind.container) {
    // Concrete quay edge with bollards.
    canvas.drawRect(shore, Paint()..color = const Color(0xFF3F474D));
    final stripe = Paint()..color = const Color(0xFFF2B705);
    for (var x = shore.left; x < shore.right; x += 60) {
      canvas.drawRect(Rect.fromLTWH(x, shore.top, 30, 6), stripe);
    }
    for (var x = shore.left; x < shore.right; x += 140) {
      canvas.drawCircle(Offset(x, shore.top - 10), 6, Paint()..color = const Color(0xFF222222));
    }
  } else {
    // Beach and surf.
    canvas.drawRect(shore, Paint()..color = const Color(0xFFF1DEB0));
    canvas.drawRect(Rect.fromLTRB(shore.left, shore.top, shore.right, shore.top + 14), Paint()..color = const Color(0xCCFFFFFF));
  }
}

void _drawProp(Canvas canvas, PropKind kind, Offset p, math.Random rnd) {
  switch (kind) {
    case PropKind.container:
      const colors = [
        Color(0xFFD64541), Color(0xFF2E86DE), Color(0xFF16A085),
        Color(0xFFF39C12), Color(0xFF8E44AD), Color(0xFF7F8C8D), Color(0xFFE67E22),
      ];
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rnd.nextInt(2) * math.pi / 2 + (rnd.nextDouble() - 0.5) * 0.08);
      final stack = 1 + rnd.nextInt(3);
      for (var s = 0; s < stack; s++) {
        final color = colors[rnd.nextInt(colors.length)];
        final r = Rect.fromCenter(center: Offset(0, s * 26.0), width: 92, height: 24);
        canvas.drawRect(r.shift(const Offset(8, 8)), Paint()..color = const Color(0x40000000));
        canvas.drawRect(
          r,
          Paint()..shader = ui.Gradient.linear(r.topLeft, r.bottomLeft, [_shade(color, 0.2), _shade(color, -0.2)]),
        );
        final ribs = Paint()
          ..color = const Color(0x33000000)
          ..strokeWidth = 2;
        for (var x = -40.0; x <= 40; x += 8) {
          canvas.drawLine(Offset(x, r.top + 2), Offset(x, r.bottom - 2), ribs);
        }
      }
      canvas.restore();
    case PropKind.palm:
      final size = 26 + rnd.nextDouble() * 20;
      canvas.drawCircle(p + const Offset(12, 12), size * 0.9, Paint()..color = const Color(0x33000000));
      for (var k = 0; k < 7; k++) {
        final a = k * math.pi * 2 / 7 + rnd.nextDouble() * 0.3;
        final dir = Offset(math.cos(a), math.sin(a));
        canvas.save();
        canvas.translate(p.dx + dir.dx * size * 0.5, p.dy + dir.dy * size * 0.5);
        canvas.rotate(a);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: size * 1.15, height: size * 0.42),
            Paint()..color = k.isEven ? const Color(0xFF2E8B57) : const Color(0xFF3CB371));
        canvas.restore();
      }
      canvas.drawCircle(p, size * 0.2, Paint()..color = const Color(0xFF7A5230));
    case PropKind.dune:
      final r = rnd.nextDouble();
      if (r < 0.22) {
        final g = Paint()..color = const Color(0xFF4F7942);
        canvas.drawCircle(p + const Offset(7, 7), 13, Paint()..color = const Color(0x33000000));
        canvas.drawCircle(p, 12, g);
        canvas.drawCircle(p + const Offset(11, -7), 6, g);
        canvas.drawCircle(p + const Offset(-10, 5), 5, g);
        canvas.drawCircle(p + const Offset(-3, -3), 3, Paint()..color = const Color(0xFF7DAA6A));
      } else if (r < 0.4) {
        // Rock cluster.
        for (var k = 0; k < 3; k++) {
          final o = p + Offset((rnd.nextDouble() - 0.5) * 40, (rnd.nextDouble() - 0.5) * 30);
          final s = 10 + rnd.nextDouble() * 16;
          canvas.drawCircle(o + const Offset(5, 6), s, Paint()..color = const Color(0x33000000));
          canvas.drawCircle(o, s, Paint()..color = const Color(0xFF9C6B3C));
          canvas.drawCircle(o - Offset(s * 0.3, s * 0.3), s * 0.45, Paint()..color = const Color(0xFFB98552));
        }
      } else {
        final w = 140 + rnd.nextDouble() * 180;
        final rect = Rect.fromCenter(center: p, width: w, height: w * 0.45);
        canvas.drawOval(rect.shift(const Offset(0, 16)), Paint()..color = const Color(0x22000000));
        canvas.drawOval(rect, Paint()..color = const Color(0xFFEDC883));
        canvas.drawOval(rect.deflate(w * 0.12).shift(Offset(-w * 0.06, -w * 0.03)), Paint()..color = const Color(0xFFF6DBA4));
      }
  }
}

void _drawCranes(Canvas canvas, TrackGeometry t, math.Random rnd) {
  final y = t.bounds.bottom + 180;
  for (var k = 0; k < 4; k++) {
    final x = t.bounds.left + (k + 0.5) * t.bounds.width / 4;
    final base = Offset(x, y);
    if (t.distanceToCenter(base) < t.halfWidth + 120) continue;
    final leg = Paint()..color = const Color(0xFFF2B705);
    canvas.drawRect(Rect.fromCenter(center: base + const Offset(10, 10), width: 120, height: 70), Paint()..color = const Color(0x33000000));
    canvas.drawRect(Rect.fromCenter(center: base, width: 120, height: 14), leg);
    canvas.drawRect(Rect.fromCenter(center: base + const Offset(0, 40), width: 120, height: 14), leg);
    final boom = Paint()
      ..color = const Color(0xFFE0A800)
      ..strokeWidth = 12;
    canvas.drawLine(base + const Offset(0, 20), base + const Offset(0, 260), boom);
    canvas.drawRect(Rect.fromCenter(center: base + const Offset(0, 20), width: 40, height: 40), Paint()..color = const Color(0xFFC0392B));
  }
}

void _drawBeachUmbrellas(Canvas canvas, TrackGeometry t, math.Random rnd) {
  final y0 = t.bounds.top - 250;
  const colors = [Color(0xFFE74C3C), Color(0xFFF1C40F), Color(0xFF3498DB), Color(0xFF9B59B6), Color(0xFF1ABC9C)];
  for (var i = 0; i < 40; i++) {
    final p = Offset(t.bounds.left - 400 + rnd.nextDouble() * (t.bounds.width + 800), y0 + 30 + rnd.nextDouble() * 80);
    final c = colors[rnd.nextInt(colors.length)];
    canvas.drawCircle(p + const Offset(8, 8), 18, Paint()..color = const Color(0x33000000));
    for (var k = 0; k < 8; k++) {
      canvas.drawArc(Rect.fromCircle(center: p, radius: 18), k * math.pi / 4, math.pi / 4, true,
          Paint()..color = k.isEven ? c : const Color(0xFFFFFFFF));
    }
    // Towel.
    canvas.drawRect(Rect.fromLTWH(p.dx + 20, p.dy - 8, 16, 28), Paint()..color = colors[(i + 2) % colors.length]);
  }
}

void _drawTireStacks(Canvas canvas, TrackGeometry t) {
  final n = t.n;
  final hw = t.halfWidth;
  for (var i = 0; i < n; i++) {
    final c = t.curvature[i];
    if (c.abs() < 1 / 450) continue;
    var isMax = true;
    for (var k = -25; k <= 25; k++) {
      if (t.curvature[(i + k + n) % n].abs() > c.abs()) {
        isMax = false;
        break;
      }
    }
    if (!isMax) continue;
    final outside = -c.sign;
    for (var k = -3; k <= 3; k++) {
      final j = (i + k * 6 + n) % n;
      final p = t.center[j] + t.normal[j] * (outside * (hw + 36));
      if (t.distanceToCenter(p) < hw + 26) continue;
      canvas.drawCircle(p + const Offset(3, 4), 10, Paint()..color = const Color(0x44000000));
      canvas.drawCircle(p, 10, Paint()..color = (k.isEven ? const Color(0xFFE74C3C) : const Color(0xFFF5F5F5)));
      canvas.drawCircle(
          p,
          9,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xFF222222));
      canvas.drawCircle(p, 4, Paint()..color = const Color(0xFF222222));
    }
  }
}

void _drawGrandstand(Canvas canvas, TrackGeometry t, math.Random rnd) {
  final hw = t.halfWidth;
  final i0 = (t.n - (140 / t.spacing).round()) % t.n;
  for (final side in [-1.0, 1.0]) {
    final center = t.center[i0] + t.normal[i0] * (side * (hw + 95));
    var clear = true;
    for (var k = -4; k <= 4; k++) {
      final p = center + t.tangent[i0] * (k * 55.0);
      if (t.distanceToCenter(p) < hw + 45) clear = false;
    }
    if (!clear) continue;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t.headingAt(i0));
    if (side > 0) canvas.rotate(math.pi);
    const w = 460.0;
    const d = 80.0;
    canvas.drawRect(Rect.fromCenter(center: const Offset(10, 12), width: w, height: d), Paint()..color = const Color(0x44000000));
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: d), Paint()..color = const Color(0xFF6C7A89));
    const crowd = [
      Color(0xFFE74C3C), Color(0xFFF1C40F), Color(0xFF3498DB), Color(0xFFFFFFFF),
      Color(0xFF2ECC71), Color(0xFFE67E22), Color(0xFF9B59B6), Color(0xFFFF7A1A),
    ];
    for (var row = 0; row < 4; row++) {
      final y = -d / 2 + 14 + row * 16.0;
      canvas.drawRect(Rect.fromLTWH(-w / 2 + 6, y - 6, w - 12, 12), Paint()..color = const Color(0xFF4A5560));
      for (var x = -w / 2 + 12; x < w / 2 - 8; x += 9) {
        if (rnd.nextDouble() < 0.12) continue;
        canvas.drawCircle(Offset(x + rnd.nextDouble() * 2, y), 4, Paint()..color = crowd[rnd.nextInt(crowd.length)]);
      }
    }
    // Roof edge stripe.
    canvas.drawRect(Rect.fromLTWH(-w / 2, d / 2 - 8, w, 8), Paint()..color = const Color(0xFFFF7A1A));
    canvas.restore();
    break;
  }
}

void _drawStartLine(Canvas canvas, TrackGeometry t) {
  final hw = t.halfWidth;
  final c0 = t.center[0];
  final tan = t.tangent[0];
  final nrm = t.normal[0];
  const sq = 12.0;
  final cols = ((hw * 2) / sq).floor();
  for (var r = 0; r < 2; r++) {
    for (var c = 0; c < cols; c++) {
      final paint = Paint()..color = ((r + c) % 2 == 0) ? const Color(0xFFFFFFFF) : const Color(0xFF111111);
      final o = c0 + nrm * (-hw + c * sq) + tan * (r * sq);
      final path = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + nrm.dx * sq, o.dy + nrm.dy * sq)
        ..lineTo(o.dx + nrm.dx * sq + tan.dx * sq, o.dy + nrm.dy * sq + tan.dy * sq)
        ..lineTo(o.dx + tan.dx * sq, o.dy + tan.dy * sq)
        ..close();
      canvas.drawPath(path, paint);
    }
  }
  // Grid slot markings.
  final mark = Paint()
    ..color = const Color(0xCCFFFFFF)
    ..strokeWidth = 3;
  for (var k = 0; k < 4; k++) {
    final back = (((k ~/ 2) + 1) * 80 / t.spacing).round();
    final i = (t.n - back) % t.n;
    final lat = (k.isEven ? -1 : 1) * hw * 0.42;
    final front = t.center[i] + t.normal[i] * lat + t.tangent[i] * 34;
    canvas.drawLine(front - t.normal[i] * 16, front + t.normal[i] * 16, mark);
  }
}

// ------------------------------------------------------------------ Cars

/// Draws a car centred on the origin, facing +x.
void paintCar(
  Canvas canvas,
  CarSpec spec, {
  bool braking = false,
  bool nitro = false,
  bool champion = false,
  double time = 0,
  bool headlights = true,
}) {
  final len = spec.length;
  final wid = spec.width;
  final color = spec.color;

  if (headlights) {
    final beam = Path()
      ..moveTo(len / 2, -wid * 0.35)
      ..lineTo(len / 2 + 70, -wid * 0.9)
      ..lineTo(len / 2 + 70, wid * 0.9)
      ..lineTo(len / 2, wid * 0.35)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = ui.Gradient.linear(Offset(len / 2, 0), Offset(len / 2 + 70, 0), const [Color(0x40FFF6C2), Color(0x00FFF6C2)]),
    );
  }

  if (nitro) {
    final flick = 0.7 + 0.3 * math.sin(time * 50);
    final flame = Path()
      ..moveTo(-len / 2, -wid * 0.32)
      ..lineTo(-len / 2 - 40 * flick, 0)
      ..lineTo(-len / 2, wid * 0.32)
      ..close();
    canvas.drawPath(flame, Paint()..color = const Color(0xCC4FD8FF));
    final core = Path()
      ..moveTo(-len / 2, -wid * 0.15)
      ..lineTo(-len / 2 - 20 * flick, 0)
      ..lineTo(-len / 2, wid * 0.15)
      ..close();
    canvas.drawPath(core, Paint()..color = const Color(0xFFFFFFFF));
  }

  // Shadow.
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(5, 6), width: len + 2, height: wid + 2), const Radius.circular(8)),
    Paint()..color = const Color(0x55000000),
  );
  // Wheels.
  final wheel = Paint()..color = const Color(0xFF151515);
  for (final fx in [len * 0.3, -len * 0.3]) {
    for (final fy in [wid / 2, -wid / 2]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, fy), width: len * 0.22, height: 7), const Radius.circular(2)),
        wheel,
      );
    }
  }

  Paint bodyPaint(Rect r, Color c) => Paint()
    ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [_shade(c, 0.35), c, _shade(c, -0.35)], const [0, 0.45, 1]);

  if (spec.isTruck) {
    final box = Rect.fromLTWH(-len / 2, -wid / 2, len * 0.62, wid);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(3)), bodyPaint(box, const Color(0xFFE2E2E2)));
    final ribs = Paint()
      ..color = const Color(0x30000000)
      ..strokeWidth = 1.5;
    for (var x = box.left + 6; x < box.right - 2; x += 6) {
      canvas.drawLine(Offset(x, box.top + 2), Offset(x, box.bottom - 2), ribs);
    }
    // Logo stripe on the cargo box.
    canvas.drawRect(Rect.fromLTWH(box.left + 4, -3, box.width - 8, 6), Paint()..color = color);
    final cab = Rect.fromLTWH(-len / 2 + len * 0.65, -wid / 2 + 1, len * 0.35, wid - 2);
    canvas.drawRRect(RRect.fromRectAndRadius(cab, const Radius.circular(6)), bodyPaint(cab, color));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cab.left + cab.width * 0.45, cab.top + 3, cab.width * 0.32, cab.height - 6), const Radius.circular(3)),
      Paint()..shader = ui.Gradient.linear(Offset(cab.left, 0), Offset(cab.right, 0), const [Color(0xFF5DADE2), Color(0xFF1B2631)]),
    );
  } else {
    final r = Rect.fromCenter(center: Offset.zero, width: len, height: wid);
    final body = Path()
      ..moveTo(-len / 2 + 4, -wid / 2)
      ..lineTo(len * 0.28, -wid / 2)
      ..quadraticBezierTo(len / 2, -wid * 0.42, len / 2, 0)
      ..quadraticBezierTo(len / 2, wid * 0.42, len * 0.28, wid / 2)
      ..lineTo(-len / 2 + 4, wid / 2)
      ..quadraticBezierTo(-len / 2, wid / 2, -len / 2, wid * 0.35)
      ..lineTo(-len / 2, -wid * 0.35)
      ..quadraticBezierTo(-len / 2, -wid / 2, -len / 2 + 4, -wid / 2)
      ..close();
    canvas.drawPath(body, bodyPaint(r, color));
    // Twin racing stripes.
    final stripe = Paint()..color = spec.accent;
    canvas.drawRect(Rect.fromLTWH(-len / 2 + 2, -wid * 0.16, len - 6, wid * 0.1), stripe);
    canvas.drawRect(Rect.fromLTWH(-len / 2 + 2, wid * 0.06, len - 6, wid * 0.1), stripe);
    // Cockpit glass.
    final glass = Rect.fromLTWH(-len * 0.14, -wid * 0.36, len * 0.36, wid * 0.72);
    canvas.drawRRect(
      RRect.fromRectAndRadius(glass, const Radius.circular(5)),
      Paint()..shader = ui.Gradient.linear(glass.centerRight, glass.centerLeft, const [Color(0xFF85C1E9), Color(0xFF17202A)]),
    );
    // Rear wing.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(-len / 2 - 3, -wid / 2 - 1, 6, wid + 2), const Radius.circular(2)),
      Paint()..color = _shade(spec.accent, -0.1),
    );
    // Highlight.
    canvas.drawLine(
        Offset(-len * 0.35, -wid * 0.4),
        Offset(len * 0.25, -wid * 0.4),
        Paint()
          ..color = const Color(0x66FFFFFF)
          ..strokeWidth = 2);
  }

  // Lights.
  final head = Paint()..color = const Color(0xFFFFF6C2);
  canvas.drawCircle(Offset(len / 2 - 3, -wid * 0.3), 2.6, head);
  canvas.drawCircle(Offset(len / 2 - 3, wid * 0.3), 2.6, head);
  final tail = Paint()..color = braking ? const Color(0xFFFF2D2D) : const Color(0xFF8B0000);
  canvas.drawRect(Rect.fromLTWH(-len / 2 - 1, -wid * 0.42, 3, wid * 0.22), tail);
  canvas.drawRect(Rect.fromLTWH(-len / 2 - 1, wid * 0.2, 3, wid * 0.22), tail);
  if (braking) {
    final glow = Paint()..color = const Color(0x55FF2D2D);
    canvas.drawCircle(Offset(-len / 2 - 2, -wid * 0.3), 9, glow);
    canvas.drawCircle(Offset(-len / 2 - 2, wid * 0.3), 9, glow);
  }

  if (champion) {
    final crown = Path()
      ..moveTo(-6, -5)
      ..lineTo(-6, 5)
      ..lineTo(6, 5)
      ..lineTo(6, -5)
      ..lineTo(2, -1)
      ..lineTo(0, -6)
      ..lineTo(-2, -1)
      ..close();
    canvas.save();
    canvas.rotate(math.pi / 2);
    canvas.drawPath(crown, Paint()..color = const Color(0xFFFFD700));
    canvas.restore();
  }
}

// ------------------------------------------------------------------ Painter

class RacePainter extends CustomPainter {
  RacePainter({
    required this.sim,
    required this.camera,
    required this.trackPicture,
    required this.effects,
    required super.repaint,
    this.showPlayerMarker = true,
    this.vignette = true,
  });

  final RaceSim sim;
  final RaceCamera camera;
  final ui.Picture trackPicture;
  final Effects effects;
  final bool showPlayerMarker;
  final bool vignette;

  @override
  void paint(Canvas canvas, Size size) {
    final t = sim.track;
    canvas.drawRect(Offset.zero & size, Paint()..color = t.def.theme.ground);

    final base = size.shortestSide / 540;
    final rnd = math.Random((sim.time * 60).floor());
    final sx = sim.shake > 0 ? (rnd.nextDouble() - 0.5) * sim.shake : 0.0;
    final sy = sim.shake > 0 ? (rnd.nextDouble() - 0.5) * sim.shake : 0.0;

    canvas.save();
    // Tall (portrait) screens: car sits lower so more road ahead shows.
    final anchorY = size.height * (size.height > size.width ? 0.66 : 0.56);
    canvas.translate(size.width / 2 + sx, anchorY + sy);
    canvas.rotate(-math.pi / 2 - camera.angle);
    canvas.scale(base * camera.zoom);
    canvas.translate(-camera.pos.dx, -camera.pos.dy);

    canvas.drawPicture(trackPicture);

    final skid = Paint()
      ..color = const Color(0x50000000)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final s in sim.skids) {
      canvas.drawLine(s.a, s.b, skid);
    }

    _drawPickups(canvas);
    effects.paintBelow(canvas);

    for (final car in sim.cars) {
      if (!car.isPlayer) _drawCar(canvas, car);
    }
    _drawCar(canvas, sim.player);
    effects.paintAbove(canvas);
    _drawGantry(canvas);

    canvas.restore();

    if (sim.player.nitroActive) _speedLines(canvas, size);
    if (vignette) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(size.width / 2, size.height / 2),
            size.longestSide * 0.62,
            const [Color(0x00000000), Color(0x00000000), Color(0x77000000)],
            const [0, 0.6, 1],
          ),
      );
    }
  }

  void _drawPickups(Canvas canvas) {
    final pulse = 0.5 + 0.5 * math.sin(sim.time * 6);
    for (final p in sim.pickups) {
      if (!p.active) continue;
      canvas.drawCircle(p.pos, 24 + pulse * 6, Paint()..color = const Color(0x334FD8FF));
      canvas.drawCircle(p.pos, 16, Paint()..color = const Color(0x664FD8FF));
      canvas.drawCircle(
        p.pos,
        13,
        Paint()..shader = ui.Gradient.radial(p.pos - const Offset(4, 4), 16, const [Color(0xFF8BE9FF), Color(0xFF1B6CFF)]),
      );
      final bolt = Path()
        ..moveTo(p.pos.dx + 2, p.pos.dy - 9)
        ..lineTo(p.pos.dx - 5, p.pos.dy + 1)
        ..lineTo(p.pos.dx, p.pos.dy + 1)
        ..lineTo(p.pos.dx - 2, p.pos.dy + 9)
        ..lineTo(p.pos.dx + 5, p.pos.dy - 1)
        ..lineTo(p.pos.dx, p.pos.dy - 1)
        ..close();
      canvas.drawPath(bolt, Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  void _drawCar(Canvas canvas, RaceCar car) {
    if (car.isPlayer && showPlayerMarker) {
      canvas.drawCircle(car.pos, car.stats.length * 0.8, Paint()..color = const Color(0x22FFFFFF));
      canvas.drawCircle(
        car.pos,
        car.stats.length * 0.8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x88FFFFFF),
      );
    }
    canvas.save();
    canvas.translate(car.pos.dx, car.pos.dy);
    canvas.rotate(car.heading);
    paintCar(
      canvas,
      car.stats.spec,
      braking: car.brake && !car.drifting,
      nitro: car.nitroActive,
      champion: car.isChampion,
      time: sim.time,
    );
    canvas.restore();
  }

  /// Start/finish gantry with race lights: red during the countdown, then green.
  void _drawGantry(Canvas canvas) {
    final t = sim.track;
    final hw = t.halfWidth + 22;
    final c = t.center[0];
    final nrm = t.normal[0];
    final a = c - nrm * hw;
    final b = c + nrm * hw;
    canvas.drawLine(
        a + const Offset(14, 18),
        b + const Offset(14, 18),
        Paint()
          ..color = const Color(0x44000000)
          ..strokeWidth = 18);
    canvas.drawLine(
        a,
        b,
        Paint()
          ..color = const Color(0xFF2C3E50)
          ..strokeWidth = 16);
    canvas.drawLine(
        a,
        b,
        Paint()
          ..color = const Color(0xFFFF7A1A)
          ..strokeWidth = 4);
    for (final end in [a, b]) {
      canvas.drawCircle(end, 12, Paint()..color = const Color(0xFF1C2833));
    }
    final lit = sim.started ? 5 : ((3 - sim.countdown) / 3 * 5).floor().clamp(0, 5);
    for (var k = 0; k < 5; k++) {
      final p = c + nrm * ((k - 2) * 22.0);
      final on = k < lit;
      final col = sim.started ? const Color(0xFF2ECC71) : const Color(0xFFFF2D2D);
      if (on) canvas.drawCircle(p, 11, Paint()..color = col.withValues(alpha: 0.35));
      canvas.drawCircle(p, 6, Paint()..color = on ? col : const Color(0xFF444444));
    }
  }

  void _speedLines(Canvas canvas, Size size) {
    final rnd = math.Random((sim.time * 30).floor());
    final center = Offset(size.width / 2, size.height * (size.height > size.width ? 0.66 : 0.56));
    final paint = Paint()
      ..strokeWidth = 2
      ..color = const Color(0x55FFFFFF);
    for (var i = 0; i < 26; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final r0 = size.longestSide * (0.35 + rnd.nextDouble() * 0.2);
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(center + dir * r0, center + dir * (r0 + 60 + rnd.nextDouble() * 80), paint);
    }
  }

  @override
  bool shouldRepaint(covariant RacePainter oldDelegate) => true;
}

/// Small overview map for the HUD.
class MinimapPainter extends CustomPainter {
  MinimapPainter({required this.sim, required super.repaint});
  final RaceSim sim;

  @override
  void paint(Canvas canvas, Size size) {
    final t = sim.track;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      Paint()..color = const Color(0x77000000),
    );
    final map = trackOutline(t, size, padding: 8);
    canvas.drawPath(
      map.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xDDFFFFFF),
    );
    canvas.drawCircle(map.map(t.center[0]), 3.5, Paint()..color = const Color(0xFF7CFF8A));
    for (final car in sim.cars) {
      if (car.isPlayer) continue;
      canvas.drawCircle(map.map(car.pos), 4, Paint()..color = car.color);
    }
    canvas.drawCircle(map.map(sim.player.pos), 6, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawCircle(map.map(sim.player.pos), 4, Paint()..color = sim.player.color);
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => true;
}

class TrackOutline {
  TrackOutline(this.path, this.map);
  final Path path;
  final Offset Function(Offset) map;
}

TrackOutline trackOutline(TrackGeometry t, Size size, {double padding = 6}) {
  final b = t.bounds;
  final scale = math.min((size.width - padding * 2) / b.width, (size.height - padding * 2) / b.height);
  final ox = (size.width - b.width * scale) / 2;
  final oy = (size.height - b.height * scale) / 2;
  Offset map(Offset p) => Offset(ox + (p.dx - b.left) * scale, oy + (p.dy - b.top) * scale);
  final path = Path()..addPolygon([for (var i = 0; i < t.n; i += 4) map(t.center[i])], true);
  return TrackOutline(path, map);
}

/// Track preview for menu cards.
class TrackPreviewPainter extends CustomPainter {
  TrackPreviewPainter(this.track);
  final TrackGeometry track;

  @override
  void paint(Canvas canvas, Size size) {
    final theme = track.def.theme;
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));
    canvas.drawRRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, size.height), [_shade(theme.ground, 0.15), _shade(theme.ground, -0.2)]),
    );
    final o = trackOutline(track, size, padding: 9);
    canvas.drawPath(
      o.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round
        ..color = theme.curbA,
    );
    canvas.drawPath(
      o.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = theme.road,
    );
    canvas.drawCircle(o.map(track.center[0]), 3.5, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(covariant TrackPreviewPainter oldDelegate) => oldDelegate.track != track;
}

/// Big car picture for the garage.
class CarPreviewPainter extends CustomPainter {
  CarPreviewPainter(this.spec, {this.angle});
  final CarSpec spec;

  /// Turn the car by this angle (radians); null = side-on, as big as fits.
  final double? angle;

  @override
  void paint(Canvas canvas, Size size) {
    final a = angle;
    final scale = a == null
        ? math.min(size.width / (spec.length + 30), size.height / (spec.width + 20))
        : math.min(size.width, size.height) / (spec.length + 16);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (a != null) canvas.rotate(a);
    canvas.scale(scale);
    paintCar(canvas, spec, headlights: false);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CarPreviewPainter oldDelegate) => oldDelegate.spec != spec || oldDelegate.angle != angle;
}
