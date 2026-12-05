import 'dart:math' as math;
import 'dart:ui';

enum CarClass { c, b }

extension CarClassX on CarClass {
  String get label => this == CarClass.c ? 'Class C' : 'Class B';
  double get prizeMult => this == CarClass.c ? 1.0 : 1.8;
}

enum Upgrade { engine, tires, nitroTank, driftTuning, body }

extension UpgradeX on Upgrade {
  String get label => switch (this) {
        Upgrade.engine => 'Engine',
        Upgrade.tires => 'Tires / Grip',
        Upgrade.nitroTank => 'Nitro Tank',
        Upgrade.driftTuning => 'Drift Tuning',
        Upgrade.body => 'Body / Weight',
      };
  String get detail => switch (this) {
        Upgrade.engine => 'Top speed and acceleration',
        Upgrade.tires => 'Grip and steering',
        Upgrade.nitroTank => 'Nitro gauge size and charge rate',
        Upgrade.driftTuning => 'Easier drifts, more drift points',
        Upgrade.body => 'Durability: lose less speed in crashes',
      };
}

/// Base specification of a car model. Speeds are world units per second.
class CarSpec {
  const CarSpec({
    required this.id,
    required this.name,
    required this.carClass,
    required this.color,
    required this.accent,
    required this.length,
    required this.width,
    required this.maxSpeed,
    required this.accel,
    required this.turnRate,
    required this.grip,
    required this.driftGrip,
    required this.driftScore,
    required this.nitroCapacity,
    required this.nitroCharge,
    required this.nitroBoost,
    required this.durability,
    required this.mass,
    this.price = 0,
    this.maxUpgrade = 3,
    this.isTruck = false,
    this.description = '',
  });

  final String id;
  final String name;
  final CarClass carClass;
  final Color color;
  final Color accent;
  final double length;
  final double width;
  final double maxSpeed;
  final double accel;
  final double turnRate;
  final double grip;

  /// Lateral grip while drifting: lower slides more.
  final double driftGrip;
  final double driftScore;

  /// Seconds of boost a full gauge holds.
  final double nitroCapacity;
  final double nitroCharge;
  final double nitroBoost;

  /// 0..1, how much speed is kept in a crash.
  final double durability;
  final double mass;
  final int price;
  final int maxUpgrade;
  final bool isTruck;
  final String description;

  CarSpec recolor(Color color, Color accent) => CarSpec(
        id: id,
        name: name,
        carClass: carClass,
        color: color,
        accent: accent,
        length: length,
        width: width,
        maxSpeed: maxSpeed,
        accel: accel,
        turnRate: turnRate,
        grip: grip,
        driftGrip: driftGrip,
        driftScore: driftScore,
        nitroCapacity: nitroCapacity,
        nitroCharge: nitroCharge,
        nitroBoost: nitroBoost,
        durability: durability,
        mass: mass,
        price: price,
        maxUpgrade: maxUpgrade,
        isTruck: isTruck,
        description: description,
      );
}

/// Effective values after upgrades, used by the simulation.
class CarStats {
  const CarStats({
    required this.spec,
    required this.maxSpeed,
    required this.accel,
    required this.turnRate,
    required this.grip,
    required this.driftGrip,
    required this.driftScore,
    required this.nitroCapacity,
    required this.nitroCharge,
    required this.nitroBoost,
    required this.durability,
    required this.mass,
  });

  final CarSpec spec;
  final double maxSpeed;
  final double accel;
  final double turnRate;
  final double grip;
  final double driftGrip;
  final double driftScore;
  final double nitroCapacity;
  final double nitroCharge;
  final double nitroBoost;
  final double durability;
  final double mass;

  double get length => spec.length;
  double get width => spec.width;
}

CarStats computeStats(CarSpec s, [Map<Upgrade, int> levels = const {}]) {
  int l(Upgrade u) => levels[u] ?? 0;
  return CarStats(
    spec: s,
    maxSpeed: s.maxSpeed * (1 + 0.04 * l(Upgrade.engine)),
    accel: s.accel * (1 + 0.06 * l(Upgrade.engine)),
    turnRate: s.turnRate * (1 + 0.03 * l(Upgrade.tires)),
    grip: s.grip * (1 + 0.06 * l(Upgrade.tires)),
    driftGrip: s.driftGrip * (1 - 0.05 * l(Upgrade.driftTuning)),
    driftScore: s.driftScore * (1 + 0.1 * l(Upgrade.driftTuning)),
    nitroCapacity: s.nitroCapacity * (1 + 0.15 * l(Upgrade.nitroTank)),
    nitroCharge: s.nitroCharge * (1 + 0.08 * l(Upgrade.nitroTank)),
    nitroBoost: s.nitroBoost,
    durability: math.min(0.95, s.durability + 0.04 * l(Upgrade.body)),
    mass: s.mass * (1 + 0.05 * l(Upgrade.body)),
  );
}

int upgradeCost(CarSpec s, int currentLevel) =>
    ((200 + 150 * currentLevel) * s.carClass.prizeMult).round();

const truck = CarSpec(
  id: 'truck',
  name: 'Hauler T1',
  carClass: CarClass.c,
  color: Color(0xFFE07A1F),
  accent: Color(0xFF2B2B2B),
  length: 60,
  width: 30,
  maxSpeed: 340,
  accel: 175,
  turnRate: 2.05,
  grip: 7,
  driftGrip: 1.7,
  driftScore: 0.8,
  nitroCapacity: 2.0,
  nitroCharge: 0.85,
  nitroBoost: 1.32,
  durability: 0.85,
  mass: 2.0,
  maxUpgrade: 3,
  isTruck: true,
  description: 'Your trusty truck. Heavy and slow to turn, but shrugs off crashes.',
);

const comet = CarSpec(
  id: 'comet',
  name: 'Street Comet',
  carClass: CarClass.c,
  color: Color(0xFF2E86DE),
  accent: Color(0xFFF5F5F5),
  length: 46,
  width: 24,
  maxSpeed: 385,
  accel: 225,
  turnRate: 2.45,
  grip: 8,
  driftGrip: 1.15,
  driftScore: 1.1,
  nitroCapacity: 2.5,
  nitroCharge: 1.0,
  nitroBoost: 1.36,
  durability: 0.5,
  mass: 1.0,
  price: 1200,
  maxUpgrade: 4,
  description: 'Light sports car. Quick to turn, easy to drift.',
);

const apex = CarSpec(
  id: 'apex',
  name: 'Apex GT',
  carClass: CarClass.b,
  color: Color(0xFFC0392B),
  accent: Color(0xFF1B1B1B),
  length: 48,
  width: 24,
  maxSpeed: 445,
  accel: 275,
  turnRate: 2.65,
  grip: 9,
  driftGrip: 1.0,
  driftScore: 1.3,
  nitroCapacity: 3.0,
  nitroCharge: 1.15,
  nitroBoost: 1.4,
  durability: 0.45,
  mass: 1.1,
  price: 3500,
  maxUpgrade: 5,
  description: 'World-class racer, the fastest car. Unlocks with a top-2 finish in the Class C Championship.',
);

const playerCars = <CarSpec>[truck, comet, apex];

CarSpec carById(String id) =>
    playerCars.firstWhere((c) => c.id == id, orElse: () => truck);

class AiDriver {
  const AiDriver(this.name, this.spec, this.skill, {this.champion = false});
  final String name;
  final CarSpec spec;

  /// Multiplies top speed and acceleration.
  final double skill;
  final bool champion;
}

final _classC = <AiDriver>[
  AiDriver('Dusty Rivera',
      comet.recolor(const Color(0xFF27AE60), const Color(0xFF0E3B22)), 0.84),
  AiDriver('Mika Sato',
      comet.recolor(const Color(0xFFE84393), const Color(0xFFFFFFFF)), 0.88),
  AiDriver('Bram Kowal',
      comet.recolor(const Color(0xFF8E44AD), const Color(0xFFF1C40F)), 0.80),
];

final _classB = <AiDriver>[
  AiDriver('Lena Volk',
      apex.recolor(const Color(0xFF16A085), const Color(0xFFFFFFFF)), 0.90),
  AiDriver('Ozzy Grant',
      apex.recolor(const Color(0xFFF39C12), const Color(0xFF1B1B1B)), 0.93),
  AiDriver('Rex Vortex',
      apex.recolor(const Color(0xFF111111), const Color(0xFFFFD700)), 1.04,
      champion: true),
];

List<AiDriver> aiFor(CarClass c) => c == CarClass.c ? _classC : _classB;
