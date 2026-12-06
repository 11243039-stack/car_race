import 'dart:ui';

import '../data/cars.dart';
import '../data/tracks.dart';
import 'race_sim.dart';
import 'track_geometry.dart';

class RaceConfig {
  const RaceConfig({
    required this.track,
    required this.playerCar,
    required this.playerLevels,
    this.laps = 2,
    this.modeLabel = 'Career',
    this.playerName = 'You',
  });

  final TrackDef track;
  final CarSpec playerCar;
  final Map<Upgrade, int> playerLevels;
  final int laps;
  final String modeLabel;
  final String playerName;
}

RaceSim buildRace(RaceConfig c) {
  final ais = aiFor(c.playerCar.carClass);
  const lanes = [-0.6, 0.6, 0.0];
  final cars = <RaceCar>[
    for (var i = 0; i < ais.length; i++)
      RaceCar(
        name: ais[i].name,
        stats: computeStats(ais[i].spec),
        aiSkill: ais[i].skill,
        laneBias: lanes[i % lanes.length],
        isChampion: ais[i].champion,
      ),
    // The player starts at the back of the grid.
    RaceCar(name: c.playerName, stats: computeStats(c.playerCar, c.playerLevels), isPlayer: true),
  ];
  return RaceSim(track: TrackGeometry.of(c.track), laps: c.laps, cars: cars);
}

class ResultRow {
  const ResultRow({
    required this.name,
    required this.position,
    required this.isPlayer,
    required this.color,
    required this.finishTime,
    required this.isChampion,
  });

  final String name;
  final int position;
  final bool isPlayer;
  final Color color;

  /// Null when the car had not crossed the line when the race ended.
  final double? finishTime;
  final bool isChampion;
}

class RaceResult {
  const RaceResult({
    required this.track,
    required this.rows,
    required this.playerPosition,
    required this.driftScore,
    required this.bestLap,
    required this.totalTime,
  });

  final TrackDef track;
  final List<ResultRow> rows;
  final int playerPosition;
  final int driftScore;
  final double? bestLap;
  final double totalTime;

  static RaceResult fromSim(RaceSim sim) {
    final order = sim.standings();
    return RaceResult(
      track: sim.track.def,
      rows: [
        for (var i = 0; i < order.length; i++)
          ResultRow(
            name: order[i].name,
            position: i + 1,
            isPlayer: order[i].isPlayer,
            color: order[i].color,
            finishTime: order[i].finished ? order[i].finishTime : null,
            isChampion: order[i].isChampion,
          ),
      ],
      playerPosition: order.indexOf(sim.player) + 1,
      driftScore: sim.player.driftTotal.round(),
      bestLap: sim.player.bestLap,
      totalTime: sim.time,
    );
  }
}

String formatTime(double? s) {
  if (s == null) return '--:--.-';
  final m = s ~/ 60;
  final sec = s - m * 60;
  return '$m:${sec.toStringAsFixed(1).padLeft(4, '0')}';
}
