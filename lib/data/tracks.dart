import 'dart:ui';

/// Road surface. Lower grip makes cars slide (and drift) more easily.
enum Surface { dry, sand, wet }

extension SurfaceX on Surface {
  double get grip => switch (this) {
        Surface.dry => 1.0,
        Surface.sand => 0.62,
        Surface.wet => 0.55,
      };
  double get speed => switch (this) {
        Surface.dry => 1.0,
        Surface.sand => 0.95,
        Surface.wet => 0.97,
      };
  String get label => switch (this) {
        Surface.dry => 'Dry',
        Surface.sand => 'Sand',
        Surface.wet => 'Wet',
      };
}

enum PropKind { container, palm, dune }

class TrackTheme {
  const TrackTheme({
    required this.ground,
    required this.groundDetail,
    required this.road,
    required this.roadLine,
    required this.curbA,
    required this.curbB,
    required this.barrier,
    required this.prop,
  });

  final Color ground;
  final Color groundDetail;
  final Color road;
  final Color roadLine;
  final Color curbA;
  final Color curbB;
  final Color barrier;
  final PropKind prop;
}

/// A circuit is a closed loop through [points]; the race runs in point order
/// and the start/finish line sits on the first point.
class TrackDef {
  const TrackDef({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.surface,
    required this.difficulty,
    required this.feature,
    required this.halfWidth,
    required this.points,
    required this.theme,
  });

  final String id;
  final String name;
  final String subtitle;
  final Surface surface;
  final String difficulty;
  final String feature;
  final double halfWidth;
  final List<Offset> points;
  final TrackTheme theme;
}

const tracks = <TrackDef>[
  TrackDef(
    id: 'harbor',
    name: 'Harbor Yard Circuit',
    subtitle: 'Harbor',
    surface: Surface.dry,
    difficulty: 'Easy',
    feature: 'Wide corners, short straights. Good for learning.',
    halfWidth: 90,
    points: [
      Offset(950, 362),
      Offset(1400, 330),
      Offset(2200, 450),
      Offset(2900, 400),
      Offset(3350, 750),
      Offset(3250, 1400),
      Offset(2750, 1700),
      Offset(2250, 1500),
      Offset(1750, 1750),
      Offset(1250, 2100),
      Offset(600, 2000),
      Offset(250, 1350),
      Offset(500, 400),
    ],
    theme: TrackTheme(
      ground: Color(0xFF5E6B73),
      groundDetail: Color(0xFF52606A),
      road: Color(0xFF34383D),
      roadLine: Color(0xFFE8E8E8),
      curbA: Color(0xFFD7262E),
      curbB: Color(0xFFF2F2F2),
      barrier: Color(0xFFF2B705),
      prop: PropKind.container,
    ),
  ),
  TrackDef(
    id: 'coastal',
    name: 'Coastal Highway',
    subtitle: 'Seaside',
    surface: Surface.dry,
    difficulty: 'Easy–Medium',
    feature: 'Long straights for Nitro, plus hairpins.',
    halfWidth: 85,
    points: [
      Offset(1350, 450),
      Offset(2000, 450),
      Offset(3300, 450),
      Offset(3750, 620),
      Offset(3820, 960),
      Offset(3480, 1180),
      Offset(2700, 1100),
      Offset(2150, 1420),
      Offset(1550, 1250),
      Offset(950, 1480),
      Offset(430, 1330),
      Offset(270, 850),
      Offset(700, 450),
    ],
    theme: TrackTheme(
      ground: Color(0xFFD9C38F),
      groundDetail: Color(0xFFCDB57E),
      road: Color(0xFF3A3D42),
      roadLine: Color(0xFFF5F5F5),
      curbA: Color(0xFF1F6FD1),
      curbB: Color(0xFFF2F2F2),
      barrier: Color(0xFFEDEDED),
      prop: PropKind.palm,
    ),
  ),
  TrackDef(
    id: 'desert',
    name: 'Desert Dunes',
    subtitle: 'Desert',
    surface: Surface.sand,
    difficulty: 'Medium',
    feature: 'Low-grip sand makes drifting easier.',
    halfWidth: 95,
    points: [
      Offset(1300, 505),
      Offset(2000, 420),
      Offset(3400, 600),
      Offset(3720, 1300),
      Offset(3300, 2000),
      Offset(2250, 2200),
      Offset(1650, 1720),
      Offset(1050, 2200),
      Offset(420, 1920),
      Offset(260, 1200),
      Offset(600, 600),
    ],
    theme: TrackTheme(
      ground: Color(0xFFE2B66E),
      groundDetail: Color(0xFFD6A65C),
      road: Color(0xFFB98E55),
      roadLine: Color(0xFFF7E4C0),
      curbA: Color(0xFFC0492B),
      curbB: Color(0xFFF3E2C3),
      barrier: Color(0xFF8A5A2B),
      prop: PropKind.dune,
    ),
  ),
];

// ------------------------------------------------------------------ Medals

enum Medal {
  gold('Gold', Color(0xFFFFC94D)),
  silver('Silver', Color(0xFFC9D1DA)),
  bronze('Bronze', Color(0xFFCD7F32));

  const Medal(this.label, this.color);
  final String label;
  final Color color;
}

/// Lap time (seconds) needed for gold, silver and bronze on each track.
/// Set from simulated laps: bronze is reachable with the truck, silver
/// with the Street Comet, gold needs the Apex GT and a clean lap.
const Map<String, List<double>> medalTimes = {
  'harbor': [21.5, 25.0, 28.0],
  'coastal': [21.0, 24.5, 27.0],
  'desert': [23.0, 27.0, 32.0],
};

/// Medal for a lap of [lap] seconds on [trackId], or null.
Medal? medalFor(String trackId, double? lap) {
  final t = medalTimes[trackId];
  if (t == null || lap == null) return null;
  for (var i = 0; i < Medal.values.length; i++) {
    if (lap <= t[i]) return Medal.values[i];
  }
  return null;
}

/// The next medal to aim for after [current] (null = already gold).
Medal? nextMedal(Medal? current) => switch (current) {
      null => Medal.bronze,
      Medal.bronze => Medal.silver,
      Medal.silver => Medal.gold,
      Medal.gold => null,
    };

/// Lap time needed for [medal] on [trackId].
double medalTime(String trackId, Medal medal) => medalTimes[trackId]![medal.index];
