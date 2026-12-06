import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/cars.dart';
import '../data/tracks.dart';
import '../game/race_painter.dart';
import '../game/race_screen.dart';
import '../game/race_setup.dart';
import '../game/steering.dart';
import '../game/track_geometry.dart';
import '../platform/browser.dart';
import '../platform/sound.dart';
import 'backdrop.dart';
import 'common.dart';
import 'fullscreen.dart';
import 'story.dart';
import 'tutorial.dart';

const _racePrize = [600, 350, 200, 100];
const champPoints = [10, 6, 3, 1];
const _champBonus = [1500, 800, 400, 0];

int careerPrize(int pos, int trackIndex, CarClass c) =>
    (_racePrize[(pos - 1).clamp(0, 3)] * (1 + 0.3 * trackIndex) * c.prizeMult).round();

int driftBonus(int drift) => drift ~/ 8;

Future<RaceResult?> runRace(BuildContext context, RaceConfig config) async {
  final result = await Navigator.of(context).push<RaceResult>(
    MaterialPageRoute(builder: (_) => RaceScreen(config: config)),
  );
  if (result != null) {
    _lastRecord = Game.profile.recordLap(config.track.id, result.bestLap);
    Game.save();
  }
  return result;
}

/// Whether the race that just finished set a new lap record.
bool _lastRecord = false;

/// Shown after unlock-relevant events.
Future<void> checkUnlockStory(BuildContext context) async {
  if (Game.profile.isUnlocked(apex)) await Story.showOnce(context, Story.classB);
}

// ---------------------------------------------------------------- Menu

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  Future<void> _go(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  /// Race modes: the How to Play guide comes first, once.
  Future<void> _goRace(Widget page) async {
    await TutorialScreen.showOnce(context);
    if (!mounted) return;
    if (Game.profile.driverName.trim().isEmpty) {
      final name = await askDriverName(context, firstTime: true);
      if (name == null || !mounted) return;
      setState(() {});
    }
    if (mounted) await _go(page);
  }

  @override
  Widget build(BuildContext context) {
    final p = Game.profile;
    final car = p.selectedCar;
    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          const Positioned.fill(child: RaceBackdrop()),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.black.withValues(alpha: 0.82), Colors.black.withValues(alpha: 0.35), Colors.black.withValues(alpha: 0.7)],
                  stops: const [0, 0.5, 1],
                ),
              ),
            ),
          ),
          SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > c.maxHeight;
            final title = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
              children: [
                GameTitle(size: 50, center: !wide),
                const SizedBox(height: 14),
                MoneyChip(p.money),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(width: 64, height: 32, child: CustomPaint(painter: CarPreviewPainter(car))),
                      const SizedBox(width: 8),
                      Text('${car.name} · ${car.carClass.label}',
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            );
            final buttons = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BigButton(
                  label: 'CAREER',
                  sub: 'Race single tracks, earn money for cars and upgrades',
                  icon: Icons.flag,
                  onTap: () => _goRace(const CareerScreen()),
                ),
                const SizedBox(height: 10),
                BigButton(
                  label: 'CHAMPIONSHIP',
                  sub: '3 tracks, 2 laps each. Score points for the title',
                  icon: Icons.emoji_events,
                  color: const Color(0xFFB8860B),
                  onTap: () => _goRace(const ChampionshipScreen()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BigButton(
                        label: 'GARAGE',
                        sub: 'Select, buy, upgrade',
                        icon: Icons.garage,
                        color: const Color(0xFF2E6DA4),
                        onTap: () => _go(const GarageScreen()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: BigButton(
                        label: 'SETTINGS',
                        sub: 'Controls, sound',
                        icon: Icons.settings,
                        color: const Color(0xFF4A5560),
                        onTap: () => _go(const SettingsScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => _go(const TutorialScreen()),
                  icon: const Icon(Icons.help_outline, color: Colors.white),
                  label: const Text('HOW TO PLAY', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 1)),
                ),
              ],
            );
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: wide
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: title),
                          const SizedBox(width: 40),
                          SizedBox(width: 380, child: buttons),
                        ],
                      )
                    : Column(children: [title, const SizedBox(height: 24), buttons]),
              ),
            );
          },
        ),
          ),
          const SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(padding: EdgeInsets.all(10), child: FullscreenButton()),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Career

class CareerScreen extends StatefulWidget {
  const CareerScreen({super.key});

  @override
  State<CareerScreen> createState() => _CareerScreenState();
}

class _CareerScreenState extends State<CareerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Story.showOnce(context, Story.intro));
  }

  Future<void> _race(int trackIndex) async {
    final p = Game.profile;
    final car = p.selectedCar;
    final result = await runRace(
      context,
      RaceConfig(track: tracks[trackIndex], playerCar: car, playerLevels: p.levelsFor(car.id), modeLabel: 'Career', playerName: p.displayName),
    );
    if (result == null || !mounted) return;
    final prize = careerPrize(result.playerPosition, trackIndex, car.carClass);
    final bonus = driftBonus(result.driftScore);
    p.money += prize + bonus;
    Game.save();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ResultsScreen(
        result: result,
        lines: [('Prize for P${result.playerPosition}', prize), ('Drift Score bonus', bonus)],
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final car = Game.profile.selectedCar;
    return ScreenFrame(
      title: 'CAREER',
      actions: [MoneyChip(Game.profile.money)],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text('Car: ${car.name} · ${car.carClass.label} rivals: ${aiFor(car.carClass).map((a) => a.name).join(', ')}',
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 10),
          for (var i = 0; i < tracks.length; i++) ...[
            TrackCard(
              track: tracks[i],
              index: i,
              trailing: 'Win \$${careerPrize(1, i, car.carClass)}',
              onTap: () => _race(i),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class TrackCard extends StatelessWidget {
  const TrackCard({super.key, required this.track, required this.index, required this.onTap, this.trailing, this.done = false});
  final TrackDef track;
  final int index;
  final VoidCallback? onTap;
  final String? trailing;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final t = track.theme;
    final radius = BorderRadius.circular(14);
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(colors: [shade(t.ground, -0.55).withValues(alpha: 0.9), card.withValues(alpha: 0.9)]),
          border: Border.all(color: t.curbA.withValues(alpha: 0.5)),
        ),
        child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 104,
                height: 68,
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: TrackPreviewPainter(TrackGeometry.of(track)))),
                    Positioned(
                      left: 4,
                      top: 4,
                      child: Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: t.curbA, shape: BoxShape.circle),
                        child: Text('${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${track.name} (${track.subtitle})',
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('Surface: ${track.surface.label} · Difficulty: ${track.difficulty}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    Text(track.feature, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                    _medalLine(track.id),
                  ],
                ),
              ),
              if (done) const Icon(Icons.check_circle, color: Color(0xFF7CFF8A)),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(trailing!, style: const TextStyle(color: Color(0xFFFFC94D), fontWeight: FontWeight.w700)),
                ),
              if (onTap != null) const Icon(Icons.chevron_right, color: Colors.white54),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Championship

class ChampionshipScreen extends StatefulWidget {
  const ChampionshipScreen({super.key});

  @override
  State<ChampionshipScreen> createState() => _ChampionshipScreenState();
}

class _ChampionshipScreenState extends State<ChampionshipScreen> {
  late CarSpec car = Game.profile.selectedCar;
  int raceIndex = 0;
  final Map<String, int> points = {};
  final List<int> playerPositions = [];
  bool finished = false;

  @override
  void initState() {
    super.initState();
    _resetPoints();
    WidgetsBinding.instance.addPostFrameCallback((_) => Story.showOnce(context, Story.intro));
  }

  void _resetPoints() {
    points
      ..clear()
      ..['You'] = 0;
    for (final a in aiFor(car.carClass)) {
      points[a.name] = 0;
    }
  }

  List<MapEntry<String, int>> get table {
    final list = points.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  int get playerRank => table.indexWhere((e) => e.key == 'You') + 1;

  Future<void> _nextRace() async {
    final p = Game.profile;
    final track = tracks[raceIndex];
    final result = await runRace(
      context,
      RaceConfig(track: track, playerCar: car, playerLevels: p.levelsFor(car.id), modeLabel: 'Championship', playerName: p.displayName),
    );
    if (result == null || !mounted) return;
    for (final row in result.rows) {
      final key = row.isPlayer ? 'You' : row.name;
      points[key] = (points[key] ?? 0) + champPoints[(row.position - 1).clamp(0, 3)];
    }
    playerPositions.add(result.playerPosition);
    final prize = (careerPrize(result.playerPosition, raceIndex, car.carClass) * 0.6).round();
    final bonus = driftBonus(result.driftScore);
    p.money += prize + bonus;
    raceIndex++;

    final lines = <(String, int)>[
      ('Race prize', prize),
      ('Drift Score bonus', bonus),
    ];
    if (raceIndex >= tracks.length) {
      finished = true;
      final rank = playerRank;
      final finalBonus = (_champBonus[(rank - 1).clamp(0, 3)] * car.carClass.prizeMult).round();
      p.money += finalBonus;
      lines.add(('Championship P$rank bonus', finalBonus));
      final key = car.carClass.name;
      final prev = p.bestChampionship[key];
      if (prev == null || rank < prev) p.bestChampionship[key] = rank;
    }
    Game.save();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ResultsScreen(
        result: result,
        lines: lines,
        extra: 'Championship points +${champPoints[(result.playerPosition - 1).clamp(0, 3)]} (total ${points['You']})',
      ),
    ));
    if (!mounted) return;
    setState(() {});
    if (finished) {
      await checkUnlockStory(context);
      if (!mounted) return;
      if (car.carClass == CarClass.b && playerRank == 1) {
        await Story.showOnce(context, Story.champion);
      }
    }
  }

  void _restart() {
    setState(() {
      car = Game.profile.selectedCar;
      raceIndex = 0;
      finished = false;
      playerPositions.clear();
      _resetPoints();
    });
  }

  @override
  Widget build(BuildContext context) {
    final standings = table;
    final left = ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 16),
      children: [
        Text('${car.carClass.label} · Car: ${car.name}', style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        for (var i = 0; i < tracks.length; i++) ...[
          TrackCard(
            track: tracks[i],
            index: i,
            done: i < raceIndex,
            trailing: i < playerPositions.length ? 'P${playerPositions[i]}' : null,
            onTap: null,
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        if (!finished)
          BigButton(
            label: raceIndex == 0 ? 'Start Championship' : 'Race ${raceIndex + 1} of 3',
            sub: tracks[raceIndex].name,
            icon: Icons.play_arrow,
            onTap: _nextRace,
          )
        else
          BigButton(label: 'New Championship', icon: Icons.replay, onTap: _restart),
      ],
    );
    final right = Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 16, 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(finished ? 'Final Standings' : 'Standings',
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          const Text('Points: 10 / 6 / 3 / 1 by finishing position', style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 8),
          for (var i = 0; i < standings.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(width: 28, child: Text('${i + 1}', style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.w800))),
                  Expanded(
                    child: Text(
                      standings[i].key == 'You' ? Game.profile.displayName : standings[i].key,
                      style: TextStyle(
                        color: standings[i].key == 'You' ? accent : Colors.white,
                        fontWeight: standings[i].key == 'You' ? FontWeight.w900 : FontWeight.w500,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Text('${standings[i].value}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                ],
              ),
            ),
          if (finished) ...[
            const SizedBox(height: 10),
            Text(
              playerRank == 1 ? 'You are the ${car.carClass.label} Champion!' : 'Finished P$playerRank',
              style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 18, fontWeight: FontWeight.w900),
            ),
            if (car.carClass == CarClass.c && playerRank <= 2)
              const Text('Apex GT (Class B) unlocked! Buy it in the Garage.', style: TextStyle(color: Colors.white70)),
          ],
        ],
      ),
    );
    return ScreenFrame(
      title: 'CHAMPIONSHIP',
      actions: [MoneyChip(Game.profile.money)],
      child: LayoutBuilder(
        builder: (context, c) => c.maxWidth > 640
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Expanded(flex: 3, child: left), Expanded(flex: 2, child: SingleChildScrollView(child: right))],
              )
            : ListView(children: [SizedBox(height: 420, child: left), right]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Results

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.result, required this.lines, this.extra});
  final RaceResult result;
  final List<(String, int)> lines;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final total = lines.fold<int>(0, (s, l) => s + l.$2);
    final table = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(result.track.name, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 6),
          for (final r in result.rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(width: 30, child: Text('${r.position}', style: const TextStyle(color: Colors.white54, fontSize: 18, fontWeight: FontWeight.w900))),
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: r.color, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r.name + (r.isChampion ? ' 👑' : ''),
                      style: TextStyle(color: r.isPlayer ? accent : Colors.white, fontSize: 16, fontWeight: r.isPlayer ? FontWeight.w900 : FontWeight.w500),
                    ),
                  ),
                  Text(r.finishTime == null ? 'DNF' : formatTime(r.finishTime),
                      style: const TextStyle(color: Colors.white70, fontFeatures: [FontFeature.tabularFigures()])),
                ],
              ),
            ),
        ],
      ),
    );
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Position ${result.playerPosition}', style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 40, fontWeight: FontWeight.w900)),
        Text('Drift Score: ${result.driftScore}', style: const TextStyle(color: Colors.white, fontSize: 18)),
        Row(
          children: [
            Text('Best lap: ${formatTime(result.bestLap)}', style: const TextStyle(color: Colors.white70)),
            const SizedBox(width: 8),
            if (_lastRecord)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFF7CFF8A), borderRadius: BorderRadius.circular(8)),
                child: const Text('NEW RECORD!', style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w900)),
              )
            else if (Game.profile.bestLaps[result.track.id] != null)
              Text('Record: ${formatTime(Game.profile.bestLaps[result.track.id])}',
                  style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ],
        ),
        _raceMedal(result),
        if (extra != null) ...[const SizedBox(height: 6), Text(extra!, style: const TextStyle(color: Color(0xFF7CFF8A), fontSize: 16))],
        const SizedBox(height: 12),
        for (final l in lines)
          Text('${l.$1}: +\$${l.$2}', style: const TextStyle(color: Colors.white, fontSize: 15)),
        const Divider(color: Colors.white24),
        Text('Total +\$$total', style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 22, fontWeight: FontWeight.w900)),
        Text('Money: \$${Game.profile.money}', style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 14),
        BigButton(label: 'Continue', icon: Icons.arrow_forward, onTap: () => Navigator.of(context).pop()),
      ],
    );
    return ScreenFrame(
      title: 'RACE RESULTS',
      showBack: false,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: c.maxWidth > 640
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Expanded(child: summary), const SizedBox(width: 16), Expanded(child: table)],
                )
              : Column(children: [summary, const SizedBox(height: 16), table]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Garage

class GarageScreen extends StatefulWidget {
  const GarageScreen({super.key});

  @override
  State<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends State<GarageScreen> {
  late String viewing = Game.profile.selected;

  @override
  Widget build(BuildContext context) {
    final p = Game.profile;
    final car = carById(viewing);
    final owned = p.owned.contains(car.id);
    final unlocked = p.isUnlocked(car);
    final levels = p.levelsFor(car.id);
    final stats = computeStats(car, levels);

    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 16),
      children: [
        for (final c in playerCars) ...[
          Material(
            color: c.id == viewing ? shade(c.color, -0.55) : card.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => viewing = c.id),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    SizedBox(width: 64, height: 34, child: CustomPaint(painter: CarPreviewPainter(c))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(
                            c.carClass.label +
                                (p.selected == c.id
                                    ? ' · In use'
                                    : p.owned.contains(c.id)
                                        ? ' · Owned'
                                        : p.isUnlocked(c)
                                            ? ' · \$${c.price}'
                                            : ' · Locked'),
                            style: TextStyle(color: p.selected == c.id ? accent : Colors.white60, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    if (!p.isUnlocked(c)) const Icon(Icons.lock, color: Colors.white38, size: 20),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );

    final detailChildren = <Widget>[
        // Showroom: spotlight, floor and a big picture of the car.
        Container(
          height: 130,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: RadialGradient(
              center: const Alignment(0, -0.3),
              radius: 1.1,
              colors: [shade(car.color, -0.2).withValues(alpha: 0.85), const Color(0xFF0D1117)],
            ),
            border: Border.all(color: car.color.withValues(alpha: 0.6), width: 1.5),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 30,
                right: 30,
                bottom: 18,
                height: 18,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(40),
                    gradient: RadialGradient(colors: [Colors.white.withValues(alpha: 0.25), Colors.transparent]),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: _CompassCar(car: car),
                ),
              ),
              Positioned(
                left: 12,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                  child: Text(car.carClass.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(car.name, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
        Text(car.description, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        StatBar('Speed', (stats.maxSpeed - 280) / 260),
        StatBar('Handling', (stats.turnRate - 1.6) / 1.5),
        StatBar('Drift', (2.0 - stats.driftGrip) / 1.4 * 0.5 + stats.driftScore / 2.6 * 0.5),
        StatBar('Nitro', stats.nitroCapacity / 5.0, color: const Color(0xFF4FD8FF)),
        StatBar('Durability', stats.durability, color: const Color(0xFF7CFF8A)),
        const SizedBox(height: 10),
        if (!owned)
          BigButton(
            label: unlocked ? 'Buy \$${car.price}' : 'Locked',
            sub: unlocked
                ? (p.money >= car.price ? null : 'Not enough money')
                : 'Finish top 2 in the Class C Championship',
            icon: unlocked ? Icons.shopping_cart : Icons.lock,
            onTap: unlocked && p.money >= car.price
                ? () => setState(() {
                      p.money -= car.price;
                      p.owned.add(car.id);
                      p.selected = car.id;
                      Game.save();
                    })
                : null,
          )
        else if (p.selected != car.id)
          BigButton(
            label: 'Use this car',
            icon: Icons.check,
            onTap: () => setState(() {
              p.selected = car.id;
              Game.save();
            }),
          )
        else
          const Text('✓ In use', style: TextStyle(color: Color(0xFF7CFF8A), fontSize: 16, fontWeight: FontWeight.w800)),
        if (owned) ...[
          const SizedBox(height: 14),
          Text('Upgrades (max ${car.maxUpgrade} levels each)',
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final u in Upgrade.values) _upgradeRow(car, u, levels),
        ],
    ];

    // Portrait: a row of compact car tiles above the details.
    final picker = Row(
      children: [
        for (final c in playerCars)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => viewing = c.id),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: c.id == viewing ? shade(c.color, -0.55) : card.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.id == viewing ? c.color : Colors.transparent, width: 2),
                ),
                child: Column(
                  children: [
                    SizedBox(width: 64, height: 32, child: CustomPaint(painter: CarPreviewPainter(c))),
                    const SizedBox(height: 4),
                    Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                    Text(
                      p.selected == c.id
                          ? 'In use'
                          : p.owned.contains(c.id)
                              ? 'Owned'
                              : p.isUnlocked(c)
                                  ? '\$${c.price}'
                                  : 'Locked',
                      style: TextStyle(color: p.selected == c.id ? accent : Colors.white60, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    return ScreenFrame(
      title: 'GARAGE',
      actions: [MoneyChip(p.money)],
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 640
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 260, child: list),
                  Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(8, 0, 16, 16), children: detailChildren)),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                children: [picker, const SizedBox(height: 10), ...detailChildren],
              ),
      ),
    );
  }

  Widget _upgradeRow(CarSpec car, Upgrade u, Map<Upgrade, int> levels) {
    final p = Game.profile;
    final lv = levels[u] ?? 0;
    final maxed = lv >= car.maxUpgrade;
    final cost = upgradeCost(car, lv);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                Text(u.detail, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
          for (var i = 0; i < car.maxUpgrade; i++)
            Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(left: 3),
              decoration: BoxDecoration(color: i < lv ? accent : Colors.white12, borderRadius: BorderRadius.circular(3)),
            ),
          const SizedBox(width: 10),
          SizedBox(
            width: 92,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: maxed || p.money < cost
                  ? null
                  : () => setState(() {
                        p.money -= cost;
                        levels[u] = lv + 1;
                        Game.save();
                      }),
              child: Text(maxed ? 'MAX' : '\$$cost'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Settings

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  final steering = TiltSteering();
  late final Ticker ticker;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(_tick)..start();
  }
  Duration _last = Duration.zero;
  TiltReading reading = const TiltReading(0, 0, 0, 0, 0);
  double steer = 0;
  double _age = 0;

  void _tick(Duration e) {
    final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    reading = Browser.readTilt();
    _age += dt;
    final p = Game.profile;
    steer = steering.update(
      x: reading.x,
      y: reading.y,
      z: reading.z,
      angle: reading.angle,
      invert: p.invertSteer,
      sensitivity: p.sensitivity,
      dt: dt,
      calibrate: _age < 1.0,
    );
    setState(() {});
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Game.profile;
    return ScreenFrame(
      title: 'SETTINGS',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Tilt test: hold the phone sideways and turn it like a steering wheel',
                    style: TextStyle(color: Colors.white, fontSize: 15)),
              ),
              TextButton(
                onPressed: () => steering.recenter(),
                child: const Text('Set straight here'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: LayoutBuilder(
              builder: (context, c) => Stack(
                children: [
                  Container(decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(8))),
                  Positioned(left: c.maxWidth / 2 - 1, top: 0, bottom: 0, child: Container(width: 2, color: Colors.white38)),
                  Positioned(
                    left: (c.maxWidth / 2 - 20) + steer * (c.maxWidth / 2 - 20),
                    top: 4,
                    bottom: 4,
                    child: Container(width: 40, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(6))),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            reading.count == 0
                ? 'No sensor data yet (on a computer, use the arrow keys)'
                : 'Steer: ${steer >= 0 ? 'right' : 'left'} ${(steer.abs() * 100).round()}%  ·  '
                    'tilt ${steering.angleDeg.toStringAsFixed(0)}° (full turn at ${TiltSteering.fullLockAt(p.sensitivity).toStringAsFixed(0)}°)  ·  '
                    'screen rotation=${reading.angle.round()}°',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.badge, color: Colors.white70),
            title: const Text('Driver name', style: TextStyle(color: Colors.white)),
            subtitle: Text(p.driverName.trim().isEmpty ? 'Not set yet' : p.driverName,
                style: const TextStyle(color: Colors.white54)),
            trailing: const Icon(Icons.edit, color: Colors.white54),
            onTap: () async {
              await askDriverName(context);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            title: const Text('Sound', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Engine, tires, nitro, crashes. If silent, check the ring/silent switch.',
                style: TextStyle(color: Colors.white54)),
            value: p.soundOn,
            onChanged: (v) {
              setState(() => p.soundOn = v);
              Sound.unlock();
              Sound.setMuted(!v);
              if (v) Sound.play('pickup');
              Game.save();
            },
          ),
          SwitchListTile(
            title: const Text('Music', style: TextStyle(color: Colors.white)),
            subtitle: const Text('"Car Racing Automotive Music" by vaitsez (Pixabay)', style: TextStyle(color: Colors.white54)),
            value: p.musicOn,
            onChanged: (v) {
              setState(() => p.musicOn = v);
              Sound.unlock();
              Sound.setMusic(v);
              Game.save();
            },
          ),
          ListTile(
            title: const Text('Engine sound', style: TextStyle(color: Colors.white)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in Sound.engineChoices)
                    ChoiceChip(
                      label: Text(_engineLabel(e)),
                      selected: p.engineSound == e,
                      onSelected: (_) {
                        setState(() => p.engineSound = e);
                        Sound.unlock();
                        Sound.preview(Sound.resolveEngine(e, p.selected));
                        Game.save();
                      },
                    ),
                ],
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Steer by tilting the phone', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Straight ahead is set during the race countdown, so hold the phone however is comfortable.',
                style: TextStyle(color: Colors.white54)),
            value: p.tiltControl,
            onChanged: (v) {
              setState(() {
                p.tiltControl = v;
                if (!v) p.buttonControl = true; // always keep a way to steer
              });
              Game.save();
            },
          ),
          SwitchListTile(
            title: const Text('Show ◀ ▶ steering buttons', style: TextStyle(color: Colors.white)),
            subtitle: const Text('On-screen buttons for the left thumb. They take priority over tilt while pressed.',
                style: TextStyle(color: Colors.white54)),
            value: p.buttonControl,
            onChanged: (v) {
              setState(() {
                p.buttonControl = v;
                if (!v) p.tiltControl = true;
              });
              Game.save();
            },
          ),
          SwitchListTile(
            title: const Text('Steering assist', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Level the phone and the car straightens along the road. Makes small dodges easy.',
                style: TextStyle(color: Colors.white54)),
            value: p.steerAssist,
            onChanged: (v) {
              setState(() => p.steerAssist = v);
              Game.save();
            },
          ),
          SwitchListTile(
            title: const Text('Shake for Nitro', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Give the phone a quick shake to fire Nitro (same as the NITRO button).',
                style: TextStyle(color: Colors.white54)),
            value: p.shakeNitro,
            onChanged: (v) {
              setState(() => p.shakeNitro = v);
              Game.save();
            },
          ),
          SwitchListTile(
            title: const Text('Flick to drift', style: TextStyle(color: Colors.white)),
            subtitle: const Text('While turning, quickly tip the top edge of the phone toward you. The drift lasts while you keep turning.',
                style: TextStyle(color: Colors.white54)),
            value: p.flickDrift,
            onChanged: (v) {
              setState(() => p.flickDrift = v);
              Game.save();
            },
          ),
          SwitchListTile(
            title: const Text('Compass showroom', style: TextStyle(color: Colors.white)),
            subtitle: const Text('In the Garage, turn around to look at the car from every side.',
                style: TextStyle(color: Colors.white54)),
            value: p.compassGarage,
            onChanged: (v) {
              setState(() => p.compassGarage = v);
              Game.save();
            },
          ),
          ListTile(
            title: const Text('Camera', style: TextStyle(color: Colors.white)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in const [('track', 'Follow road (calm)'), ('car', 'Turn with car'), ('fixed', 'Fixed map')])
                    ChoiceChip(
                      label: Text(m.$2),
                      selected: p.cameraMode == m.$1,
                      onSelected: (_) {
                        setState(() => p.cameraMode = m.$1);
                        Game.save();
                      },
                    ),
                ],
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Invert steering', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Turn on if tilting right moves the bar left', style: TextStyle(color: Colors.white54)),
            value: p.invertSteer,
            onChanged: (v) {
              setState(() => p.invertSteer = v);
              Game.save();
            },
          ),
          ListTile(
            title: Text(
                'Tilt sensitivity: ${p.sensitivity.toStringAsFixed(1)}x (full turn at ${TiltSteering.fullLockAt(p.sensitivity).toStringAsFixed(0)}°)',
                style: const TextStyle(color: Colors.white)),
            subtitle: Slider(
              value: p.sensitivity,
              min: 0.6,
              max: 1.8,
              divisions: 12,
              onChanged: (v) {
                setState(() => p.sensitivity = v);
                Game.save();
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Controls: auto-accelerate · tilt the phone to steer (or ◀ ▶ buttons) · BRAKE/DRIFT on the right, NITRO on the left · hold BRAKE while turning = drift, while straight = brake\n'
            'Keyboard: ← → steer, Space brake/drift, Shift Nitro',
            style: TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Reset progress?'),
                    content: const Text('All money, cars and upgrades will be lost.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
                    ],
                  ),
                );
                if (ok == true) {
                  Game.reset();
                  setState(() {});
                }
              },
              child: const Text('Reset all progress', style: TextStyle(color: Colors.redAccent)),
            ),
          ),
        ],
      ),
    );
  }
}

String _engineLabel(String e) => const {
      'auto': 'Auto (per car)',
      'truck': 'Truck',
      'sport': 'Sport',
      'race': 'Race',
      'electric': 'Electric',
      'retro': 'Retro 8-bit',
    }[e] ?? e;

/// Showroom car that turns as the player turns around (compass).
class _CompassCar extends StatefulWidget {
  const _CompassCar({required this.car});
  final CarSpec car;

  @override
  State<_CompassCar> createState() => _CompassCarState();
}

class _CompassCarState extends State<_CompassCar> with SingleTickerProviderStateMixin {
  late final Ticker ticker;
  double? _start;
  double angle = 0;
  bool active = false;

  @override
  void initState() {
    super.initState();
    ticker = createTicker((_) {
      final r = Browser.readTilt();
      final on = Game.profile.compassGarage && r.headingCount > 0 && r.heading >= 0;
      if (!on) {
        if (active) setState(() => active = false);
        return;
      }
      _start ??= r.heading;
      // Walking around the car clockwise shows it turning the other way.
      final target = -(r.heading - _start!) * math.pi / 180;
      final next = angle + wrapAngle(target - angle) * 0.15;
      if (!active || (next - angle).abs() > 0.002) {
        setState(() {
          active = true;
          angle = next;
        });
      }
    })
      ..start();
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: CarPreviewPainter(widget.car, angle: active ? angle : null))),
        if (active)
          const Align(
            alignment: Alignment.bottomRight,
            child: Text('Turn around to see every side', style: TextStyle(color: Colors.white60, fontSize: 11)),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Medals

/// Round medal badge.
Widget medalBadge(Medal? m, {double size = 22}) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: m?.color ?? Colors.white10,
      border: Border.all(color: m == null ? Colors.white24 : Colors.white70, width: 1.5),
      boxShadow: m == null ? null : [BoxShadow(color: m.color.withValues(alpha: 0.5), blurRadius: 6)],
    ),
    child: Icon(Icons.emoji_events, size: size * 0.6, color: m == null ? Colors.white30 : Colors.black87),
  );
}

/// Track card line: best medal, lap record and the next target.
Widget _medalLine(String trackId) {
  final best = Game.profile.bestLaps[trackId];
  final m = medalFor(trackId, best);
  final next = nextMedal(m);
  return Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Row(
      children: [
        medalBadge(m, size: 20),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            [
              if (best != null) 'Lap record ${formatTime(best)}',
              if (next != null) '${next.label}: ${formatTime(medalTime(trackId, next))}' else 'All medals won!',
            ].join('  ·  '),
            style: TextStyle(color: m?.color ?? Colors.white60, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// Results line: medal earned with this race's best lap.
Widget _raceMedal(RaceResult result) {
  final id = result.track.id;
  final m = medalFor(id, result.bestLap);
  final next = nextMedal(m);
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        medalBadge(m, size: 24),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            m == null ? 'No medal this time' : '${m.label.toUpperCase()} MEDAL',
            style: TextStyle(color: m?.color ?? Colors.white60, fontSize: 15, fontWeight: FontWeight.w900),
          ),
        ),
        if (next != null) ...[
          const SizedBox(width: 8),
          Text('${next.label}: ${formatTime(medalTime(id, next))}', style: const TextStyle(color: Colors.white54, fontSize: 13)),
        ],
      ],
    ),
  );
}

// ----------------------------------------------------------- Driver name

const driverNameMax = 10;

/// Asks for the player's driver name and saves it. Returns null if cancelled.
Future<String?> askDriverName(BuildContext context, {bool firstTime = false}) async {
  final ctrl = TextEditingController(text: Game.profile.driverName);
  final name = await showDialog<String>(
    context: context,
    barrierDismissible: !firstTime,
    builder: (context) {
      void submit() {
        final v = ctrl.text.trim();
        Navigator.of(context).pop(v.isEmpty ? 'Driver' : v);
      }

      return AlertDialog(
        backgroundColor: card,
        title: Text(firstTime ? 'Who is behind the wheel?' : 'Driver name',
            style: const TextStyle(color: Color(0xFFFFC94D), fontWeight: FontWeight.w900)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (firstTime)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text('You drive a delivery truck at the harbor. What is your name?',
                      style: TextStyle(color: Colors.white70, fontSize: 15)),
                ),
              TextField(
                controller: ctrl,
                autofocus: true,
                maxLength: driverNameMax,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(
                  hintText: 'Driver',
                  hintStyle: TextStyle(color: Colors.white30),
                  counterStyle: TextStyle(color: Colors.white38),
                ),
                onSubmitted: (_) => submit(),
              ),
            ],
          ),
        ),
        actions: [
          if (!firstTime) TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: submit, child: const Text('OK')),
        ],
      );
    },
  );
  ctrl.dispose();
  if (name == null) return null;
  Game.profile.driverName = name;
  Game.save();
  return name;
}
