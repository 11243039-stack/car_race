import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data/cars.dart';
import '../data/tracks.dart';
import '../game/effects.dart';
import '../game/race_painter.dart';
import '../game/race_setup.dart';
import '../game/race_sim.dart';

/// A live AI race playing behind the menus.
class RaceBackdrop extends StatefulWidget {
  const RaceBackdrop({super.key});

  @override
  State<RaceBackdrop> createState() => _RaceBackdropState();
}

class _RaceBackdropState extends State<RaceBackdrop> with SingleTickerProviderStateMixin {
  static int _nextTrack = math.Random().nextInt(tracks.length);
  final frame = ValueNotifier<int>(0);
  late RaceSim sim;
  late ui.Picture picture;
  RaceCamera camera = RaceCamera();
  Effects effects = Effects();
  late final Ticker ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _newRace();
    ticker = createTicker(_tick)..start();
  }

  void _newRace() {
    final track = tracks[_nextTrack];
    _nextTrack = (_nextTrack + 1) % tracks.length;
    final car = playerCars[math.Random().nextInt(playerCars.length)];
    sim = buildRace(RaceConfig(track: track, playerCar: car, playerLevels: const {}))
      ..autopilot = true
      ..countdown = 0;
    // Start a little way into the lap so the view is busy straight away.
    for (var i = 0; i < 240; i++) {
      sim.step(1 / 60);
    }
    picture = buildTrackPicture(sim.track);
    camera = RaceCamera()
      ..mode = 'track'
      ..track = sim.track
      ..follow(sim.player, 0, snap: true);
    effects = Effects();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    sim.step(dt);
    effects.update(dt, sim);
    camera.follow(sim.player, dt);
    if (sim.finished || sim.time > 60) {
      final old = picture;
      _newRace();
      old.dispose();
    }
    frame.value++;
  }

  @override
  void dispose() {
    ticker.dispose();
    picture.dispose();
    frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: frame,
      builder: (context, _, _) => CustomPaint(
        painter: RacePainter(
          sim: sim,
          camera: camera,
          trackPicture: picture,
          effects: effects,
          repaint: frame,
          showPlayerMarker: false,
        ),
        size: Size.infinite,
      ),
    );
  }
}
