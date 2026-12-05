import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../data/tracks.dart';
import 'race_sim.dart';
import 'track_geometry.dart';

class RaceCamera {
  Offset pos = Offset.zero;
  double angle = 0;
  double zoom = 1;

  void follow(RaceCar car, double dt, {bool snap = false}) {
    if (snap) {
      pos = car.pos;
      angle = car.heading;
      return;
    }
    pos = car.pos;
    final k = math.min(1.0, dt * 4.5);
    angle = wrapAngle(angle + wrapAngle(car.heading - angle) * k);
    final speedRatio = (car.speed / car.stats.maxSpeed).clamp(0.0, 1.4);
    final targetZoom = 1.0 - 0.18 * speedRatio;
    zoom += (targetZoom - zoom) * math.min(1.0, dt * 2);
  }
}

/// Draws everything that never moves (ground, props, road) once.
ui.Picture buildTrackPicture(TrackGeometry t) {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final theme = t.def.theme;
  final n = t.n;
  final hw = t.halfWidth;
  final area = t.bounds.inflate(1400);

  canvas.drawRect(area, Paint()..color = theme.ground);

  final rnd = math.Random(t.def.id.hashCode);
  // Ground texture.
  final detail = Paint()..color = theme.groundDetail;
  for (var i = 0; i < 260; i++) {
    final p = Offset(
      area.left + rnd.nextDouble() * area.width,
      area.top + rnd.nextDouble() * area.height,
    );
    canvas.drawCircle(p, 20 + rnd.nextDouble() * 70, detail);
  }

  // Props, kept clear of the road.
  var placed = 0;
  var tries = 0;
  while (placed < 170 && tries < 3000) {
    tries++;
    final p = Offset(
      t.bounds.left - 500 + rnd.nextDouble() * (t.bounds.width + 1000),
      t.bounds.top - 500 + rnd.nextDouble() * (t.bounds.height + 1000),
    );
    if (t.distanceToCenter(p) < hw + 70) continue;
    _drawProp(canvas, theme.prop, p, rnd);
    placed++;
  }

  // Run-off strip and barriers.
  final centerPath = Path()..addPolygon(t.center, true);
  canvas.drawPath(
    centerPath,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (hw + 22) * 2
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(theme.ground, const Color(0xFF000000), 0.18)!,
  );
  for (final side in [-1.0, 1.0]) {
    final pts = [for (var i = 0; i < n; i++) t.center[i] + t.normal[i] * (side * (hw + 16))];
    canvas.drawPath(
      Path()..addPolygon(pts, true),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round
        ..color = theme.barrier,
    );
  }

  // Curbs on corners, white edge line elsewhere.
  final curbA = Paint()..color = theme.curbA;
  final curbB = Paint()..color = theme.curbB;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    final corner = t.curvature[i].abs() > 1 / 700;
    for (final side in [-1.0, 1.0]) {
      final inner = corner ? hw - 4 : hw - 2;
      final outer = corner ? hw + 10 : hw + 2;
      final quad = Path()
        ..moveTo(t.center[i].dx + t.normal[i].dx * side * inner, t.center[i].dy + t.normal[i].dy * side * inner)
        ..lineTo(t.center[j].dx + t.normal[j].dx * side * inner, t.center[j].dy + t.normal[j].dy * side * inner)
        ..lineTo(t.center[j].dx + t.normal[j].dx * side * outer, t.center[j].dy + t.normal[j].dy * side * outer)
        ..lineTo(t.center[i].dx + t.normal[i].dx * side * outer, t.center[i].dy + t.normal[i].dy * side * outer)
        ..close();
      canvas.drawPath(quad, corner ? (((i ~/ 3) % 2 == 0) ? curbA : curbB) : curbB);
    }
  }

  // Road surface.
  canvas.drawPath(
    centerPath,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (hw - 3) * 2
      ..strokeJoin = StrokeJoin.round
      ..color = theme.road,
  );
  if (t.def.surface == Surface.sand) {
    final sandy = Paint()..color = theme.groundDetail.withValues(alpha: 0.35);
    for (var i = 0; i < n; i += 6) {
      final off = (rnd.nextDouble() - 0.5) * hw * 1.6;
      canvas.drawCircle(t.center[i] + t.normal[i] * off, 10 + rnd.nextDouble() * 18, sandy);
    }
  }

  // Dashed center line.
  final dash = Paint()
    ..color = theme.roadLine.withValues(alpha: 0.55)
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.butt;
  for (var i = 0; i < n; i += 8) {
    canvas.drawLine(t.center[i], t.center[(i + 4) % n], dash);
  }

  // Checkered start/finish line at sample 0.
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

  return rec.endRecording();
}

void _drawProp(Canvas canvas, PropKind kind, Offset p, math.Random rnd) {
  switch (kind) {
    case PropKind.container:
      const colors = [
        Color(0xFFB03A2E), Color(0xFF1F618D), Color(0xFF117A65),
        Color(0xFFB9770E), Color(0xFF6C3483), Color(0xFF515A5A),
      ];
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate((rnd.nextInt(2)) * math.pi / 2 + (rnd.nextDouble() - 0.5) * 0.1);
      final stack = 1 + rnd.nextInt(3);
      for (var s = 0; s < stack; s++) {
        final color = colors[rnd.nextInt(colors.length)];
        final r = Rect.fromCenter(center: Offset(0, s * 26.0), width: 90, height: 24);
        canvas.drawRect(r.shift(const Offset(6, 6)), Paint()..color = const Color(0x40000000));
        canvas.drawRect(r, Paint()..color = color);
        final ribs = Paint()
          ..color = const Color(0x33000000)
          ..strokeWidth = 2;
        for (var x = -40.0; x <= 40; x += 10) {
          canvas.drawLine(Offset(x, r.top + 2), Offset(x, r.bottom - 2), ribs);
        }
      }
      canvas.restore();
    case PropKind.palm:
      final size = 26 + rnd.nextDouble() * 18;
      canvas.drawCircle(p + const Offset(8, 8), size, Paint()..color = const Color(0x33000000));
      final leaf = Paint()..color = const Color(0xFF2E8B57);
      for (var k = 0; k < 6; k++) {
        final a = k * math.pi / 3 + rnd.nextDouble() * 0.3;
        canvas.drawOval(
          Rect.fromCenter(center: p + Offset(math.cos(a), math.sin(a)) * size * 0.55, width: size * 1.1, height: size * 0.45),
          leaf,
        );
      }
      canvas.drawCircle(p, size * 0.22, Paint()..color = const Color(0xFF6E4B2A));
    case PropKind.dune:
      if (rnd.nextDouble() < 0.25) {
        // Cactus.
        final g = Paint()..color = const Color(0xFF4F7942);
        canvas.drawCircle(p + const Offset(5, 5), 12, Paint()..color = const Color(0x33000000));
        canvas.drawCircle(p, 11, g);
        canvas.drawCircle(p + const Offset(10, -6), 6, g);
        canvas.drawCircle(p + const Offset(-9, 5), 5, g);
      } else {
        final w = 120 + rnd.nextDouble() * 160;
        final r = Rect.fromCenter(center: p, width: w, height: w * 0.45);
        canvas.drawOval(r.shift(const Offset(0, 14)), Paint()..color = const Color(0x22000000));
        canvas.drawOval(r, Paint()..color = const Color(0xFFEDC883));
        canvas.drawOval(r.deflate(w * 0.12).shift(Offset(-w * 0.06, -w * 0.03)), Paint()..color = const Color(0xFFF3D69C));
      }
  }
}

class RacePainter extends CustomPainter {
  RacePainter({
    required this.sim,
    required this.camera,
    required this.trackPicture,
    required super.repaint,
  });

  final RaceSim sim;
  final RaceCamera camera;
  final ui.Picture trackPicture;

  @override
  void paint(Canvas canvas, Size size) {
    final t = sim.track;
    canvas.drawRect(Offset.zero & size, Paint()..color = t.def.theme.ground);

    final base = size.shortestSide / 540;
    final rnd = math.Random((sim.time * 60).floor());
    final sx = sim.shake > 0 ? (rnd.nextDouble() - 0.5) * sim.shake : 0.0;
    final sy = sim.shake > 0 ? (rnd.nextDouble() - 0.5) * sim.shake : 0.0;

    canvas.save();
    canvas.translate(size.width / 2 + sx, size.height * 0.68 + sy);
    canvas.rotate(-math.pi / 2 - camera.angle);
    canvas.scale(base * camera.zoom);
    canvas.translate(-camera.pos.dx, -camera.pos.dy);

    canvas.drawPicture(trackPicture);

    final skid = Paint()
      ..color = const Color(0x55000000)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final s in sim.skids) {
      canvas.drawLine(s.a, s.b, skid);
    }

    final pulse = 0.5 + 0.5 * math.sin(sim.time * 6);
    for (final p in sim.pickups) {
      if (!p.active) continue;
      canvas.drawCircle(p.pos, 20 + pulse * 4, Paint()..color = const Color(0x554FD8FF));
      canvas.drawCircle(p.pos, 13, Paint()..color = const Color(0xFF1B9CFC));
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

    for (final car in sim.cars) {
      if (!car.isPlayer) _drawCar(canvas, car);
    }
    _drawCar(canvas, sim.player);

    canvas.restore();
  }

  void _drawCar(Canvas canvas, RaceCar car) {
    final s = car.stats;
    final len = s.length;
    final wid = s.width;
    canvas.save();
    canvas.translate(car.pos.dx, car.pos.dy);
    canvas.rotate(car.heading);

    if (car.nitroActive) {
      final flick = 0.7 + 0.3 * math.sin(sim.time * 50);
      final flame = Path()
        ..moveTo(-len / 2, -wid * 0.3)
        ..lineTo(-len / 2 - 34 * flick, 0)
        ..lineTo(-len / 2, wid * 0.3)
        ..close();
      canvas.drawPath(flame, Paint()..color = const Color(0xCC4FD8FF));
      final core = Path()
        ..moveTo(-len / 2, -wid * 0.15)
        ..lineTo(-len / 2 - 18 * flick, 0)
        ..lineTo(-len / 2, wid * 0.15)
        ..close();
      canvas.drawPath(core, Paint()..color = const Color(0xFFFFFFFF));
    }

    // Shadow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(4, 5), width: len, height: wid), const Radius.circular(6)),
      Paint()..color = const Color(0x55000000),
    );
    // Wheels.
    final wheel = Paint()..color = const Color(0xFF111111);
    for (final fx in [len * 0.3, -len * 0.3]) {
      for (final fy in [wid / 2, -wid / 2]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, fy), width: len * 0.2, height: 6), const Radius.circular(2)),
          wheel,
        );
      }
    }

    if (s.spec.isTruck) {
      // Cargo box + cab.
      final box = Rect.fromLTWH(-len / 2, -wid / 2, len * 0.62, wid);
      canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(3)), Paint()..color = const Color(0xFFDADADA));
      final ribs = Paint()
        ..color = const Color(0x33000000)
        ..strokeWidth = 1.5;
      for (var x = box.left + 6; x < box.right - 2; x += 6) {
        canvas.drawLine(Offset(x, box.top + 2), Offset(x, box.bottom - 2), ribs);
      }
      final cab = Rect.fromLTWH(-len / 2 + len * 0.65, -wid / 2 + 1, len * 0.35, wid - 2);
      canvas.drawRRect(RRect.fromRectAndRadius(cab, const Radius.circular(5)), Paint()..color = car.color);
      canvas.drawRect(Rect.fromLTWH(cab.left + cab.width * 0.45, cab.top + 3, cab.width * 0.3, cab.height - 6), Paint()..color = const Color(0xFF1C2833));
    } else {
      final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: len, height: wid), const Radius.circular(7));
      canvas.drawRRect(body, Paint()..color = car.color);
      // Racing stripe.
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: len * 0.95, height: wid * 0.18), Paint()..color = car.accent);
      // Cockpit glass.
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(-len * 0.12, -wid * 0.36, len * 0.34, wid * 0.72), const Radius.circular(4)),
        Paint()..color = const Color(0xFF1C2833),
      );
      // Spoiler.
      canvas.drawRect(Rect.fromLTWH(-len / 2 - 1, -wid / 2, 5, wid), Paint()..color = car.accent);
    }

    // Headlights.
    final light = Paint()..color = const Color(0xFFFFF6C2);
    canvas.drawCircle(Offset(len / 2 - 3, -wid * 0.32), 2.5, light);
    canvas.drawCircle(Offset(len / 2 - 3, wid * 0.32), 2.5, light);

    if (car.isChampion) {
      canvas.drawCircle(Offset.zero, 5, Paint()..color = const Color(0xFFFFD700));
    }
    canvas.restore();

    if (car.isPlayer) {
      // Marker so the player always spots their own car.
      canvas.drawCircle(
        car.pos,
        len * 0.75,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x66FFFFFF),
      );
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
    final b = t.bounds;
    final scale = math.min((size.width - 12) / b.width, (size.height - 12) / b.height);
    final ox = (size.width - b.width * scale) / 2;
    final oy = (size.height - b.height * scale) / 2;
    Offset map(Offset p) => Offset(ox + (p.dx - b.left) * scale, oy + (p.dy - b.top) * scale);

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      Paint()..color = const Color(0x66000000),
    );
    final path = Path()..addPolygon([for (var i = 0; i < t.n; i += 4) map(t.center[i])], true);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xCCFFFFFF),
    );
    canvas.drawCircle(map(t.center[0]), 3, Paint()..color = const Color(0xFF7CFF8A));
    for (final car in sim.cars) {
      if (car.isPlayer) continue;
      canvas.drawCircle(map(car.pos), 3.5, Paint()..color = car.color);
    }
    canvas.drawCircle(map(sim.player.pos), 5, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawCircle(map(sim.player.pos), 3.5, Paint()..color = sim.player.color);
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => true;
}
