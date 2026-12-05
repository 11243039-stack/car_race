import 'dart:math' as math;
import 'dart:ui';

import '../data/tracks.dart';

double dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

double wrapAngle(double a) {
  while (a > math.pi) {
    a -= 2 * math.pi;
  }
  while (a < -math.pi) {
    a += 2 * math.pi;
  }
  return a;
}

/// The track's centerline sampled at equal arc-length spacing, with the
/// per-sample direction, normal, curvature and AI racing line.
class TrackGeometry {
  static final _cache = <String, TrackGeometry>{};

  /// Shared, cached geometry for a track.
  static TrackGeometry of(TrackDef def) => _cache.putIfAbsent(def.id, () => TrackGeometry(def));

  TrackGeometry(this.def, {double targetSpacing = 8}) {
    final dense = _densePolyline(def.points);
    var total = 0.0;
    for (var i = 0; i < dense.length; i++) {
      total += (dense[(i + 1) % dense.length] - dense[i]).distance;
    }
    length = total;
    final count = (total / targetSpacing).floor();
    spacing = total / count;
    center = _resample(dense, count, spacing);

    final n = center.length;
    tangent = List.generate(n, (i) {
      final d = center[(i + 1) % n] - center[(i - 1 + n) % n];
      return d / d.distance;
    });
    // Right-hand side of the driving direction (screen y points down).
    normal = tangent.map((t) => Offset(-t.dy, t.dx)).toList();

    final rawCurv = List.generate(n, (i) {
      final a0 = math.atan2(tangent[(i - 1 + n) % n].dy, tangent[(i - 1 + n) % n].dx);
      final a1 = math.atan2(tangent[(i + 1) % n].dy, tangent[(i + 1) % n].dx);
      return wrapAngle(a1 - a0) / (2 * spacing);
    });
    curvature = _smooth(rawCurv, 4);

    // Racing line: lean toward the inside of corners.
    final curvWide = _smooth(rawCurv, 14);
    final offs = curvWide
        .map((c) => (c * 200).clamp(-0.55, 0.55) * def.halfWidth)
        .toList();
    racingOffset = _smooth(offs, 25);

    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in center) {
      minX = math.min(minX, p.dx);
      minY = math.min(minY, p.dy);
      maxX = math.max(maxX, p.dx);
      maxY = math.max(maxY, p.dy);
    }
    bounds = Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  final TrackDef def;
  late final double length;
  late final double spacing;
  late final List<Offset> center;
  late final List<Offset> tangent;
  late final List<Offset> normal;
  late final List<double> curvature;
  late final List<double> racingOffset;
  late final Rect bounds;

  int get n => center.length;
  double get halfWidth => def.halfWidth;

  double headingAt(int i) => math.atan2(tangent[i].dy, tangent[i].dx);

  /// Nearest sample to [p], searching around [hint].
  int nearest(Offset p, int hint, {int window = 40}) {
    var best = hint;
    var bestD = double.infinity;
    for (var k = -window; k <= window; k++) {
      final i = (hint + k) % n;
      final idx = i < 0 ? i + n : i;
      final d = (center[idx] - p).distanceSquared;
      if (d < bestD) {
        bestD = d;
        best = idx;
      }
    }
    if (bestD > halfWidth * halfWidth * 6) return nearestGlobal(p);
    return best;
  }

  int nearestGlobal(Offset p) {
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < n; i++) {
      final d = (center[i] - p).distanceSquared;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// Distance from [p] to the centerline (coarse, for decoration placement).
  double distanceToCenter(Offset p) {
    var bestD = double.infinity;
    for (var i = 0; i < n; i += 3) {
      final d = (center[i] - p).distanceSquared;
      if (d < bestD) bestD = d;
    }
    return math.sqrt(bestD);
  }

  static List<double> _smooth(List<double> v, int radius) {
    final n = v.length;
    return List.generate(n, (i) {
      var s = 0.0;
      for (var k = -radius; k <= radius; k++) {
        s += v[(i + k + n) % n];
      }
      return s / (2 * radius + 1);
    });
  }

  static List<Offset> _densePolyline(List<Offset> pts) {
    final out = <Offset>[];
    final m = pts.length;
    for (var i = 0; i < m; i++) {
      final p0 = pts[(i - 1 + m) % m];
      final p1 = pts[i];
      final p2 = pts[(i + 1) % m];
      final p3 = pts[(i + 2) % m];
      const steps = 120;
      for (var s = 0; s < steps; s++) {
        out.add(_catmullRom(p0, p1, p2, p3, s / steps));
      }
    }
    return out;
  }

  /// Centripetal Catmull-Rom: passes through p1..p2 without loops or cusps.
  static Offset _catmullRom(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    double next(double ti, Offset a, Offset b) =>
        ti + math.sqrt(math.max((b - a).distance, 1e-6));
    const t0 = 0.0;
    final t1 = next(t0, p0, p1);
    final t2 = next(t1, p1, p2);
    final t3 = next(t2, p2, p3);
    final tt = t1 + (t2 - t1) * t;
    final a1 = p0 * ((t1 - tt) / (t1 - t0)) + p1 * ((tt - t0) / (t1 - t0));
    final a2 = p1 * ((t2 - tt) / (t2 - t1)) + p2 * ((tt - t1) / (t2 - t1));
    final a3 = p2 * ((t3 - tt) / (t3 - t2)) + p3 * ((tt - t2) / (t3 - t2));
    final b1 = a1 * ((t2 - tt) / (t2 - t0)) + a2 * ((tt - t0) / (t2 - t0));
    final b2 = a2 * ((t3 - tt) / (t3 - t1)) + a3 * ((tt - t1) / (t3 - t1));
    return b1 * ((t2 - tt) / (t2 - t1)) + b2 * ((tt - t1) / (t2 - t1));
  }

  static List<Offset> _resample(List<Offset> dense, int count, double spacing) {
    final out = <Offset>[dense.first];
    var segIdx = 0;
    var segPos = 0.0; // distance travelled along current segment
    final m = dense.length;
    while (out.length < count) {
      var need = spacing;
      while (true) {
        final a = dense[segIdx % m];
        final b = dense[(segIdx + 1) % m];
        final segLen = (b - a).distance;
        final left = segLen - segPos;
        if (left >= need) {
          segPos += need;
          final t = segLen == 0 ? 0.0 : segPos / segLen;
          out.add(Offset.lerp(a, b, t)!);
          break;
        }
        need -= left;
        segIdx++;
        segPos = 0;
      }
    }
    return out;
  }
}
