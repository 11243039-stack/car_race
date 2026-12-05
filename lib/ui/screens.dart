import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/cars.dart';
import '../data/tracks.dart';
import '../game/race_screen.dart';
import '../game/race_setup.dart';
import '../game/steering.dart';
import '../platform/browser.dart';
import 'common.dart';
import 'story.dart';

const _racePrize = [600, 350, 200, 100];
const champPoints = [10, 6, 3, 1];
const _champBonus = [1500, 800, 400, 0];

int careerPrize(int pos, int trackIndex, CarClass c) =>
    (_racePrize[(pos - 1).clamp(0, 3)] * (1 + 0.3 * trackIndex) * c.prizeMult).round();

int driftBonus(int drift) => drift ~/ 8;

Future<RaceResult?> runRace(BuildContext context, RaceConfig config) {
  return Navigator.of(context).push<RaceResult>(
    MaterialPageRoute(builder: (_) => RaceScreen(config: config)),
  );
}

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

  @override
  Widget build(BuildContext context) {
    final p = Game.profile;
    final car = p.selectedCar;
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > c.maxHeight;
            final title = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
              children: [
                const Text('PROJECT', style: TextStyle(color: Colors.white54, fontSize: 16, letterSpacing: 6, fontWeight: FontWeight.w700)),
                const Text('CIRCUIT RUSH',
                    style: TextStyle(color: accent, fontSize: 44, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, height: 1)),
                const SizedBox(height: 10),
                MoneyChip(p.money),
                const SizedBox(height: 8),
                Text('รถที่ใช้: ${car.name} (${car.carClass.label})', style: const TextStyle(color: Colors.white70, fontSize: 14)),
              ],
            );
            final buttons = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BigButton(
                  label: 'CAREER',
                  sub: 'แข่งทีละสนาม หาเงินซื้อรถและอัปเกรด',
                  icon: Icons.flag,
                  onTap: () => _go(const CareerScreen()),
                ),
                const SizedBox(height: 10),
                BigButton(
                  label: 'CHAMPIONSHIP',
                  sub: '3 สนาม สนามละ 2 รอบ เก็บคะแนนชิงแชมป์',
                  icon: Icons.emoji_events,
                  color: const Color(0xFFB8860B),
                  onTap: () => _go(const ChampionshipScreen()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BigButton(
                        label: 'โรงรถ',
                        sub: 'เลือก ซื้อ อัปเกรด',
                        icon: Icons.garage,
                        color: const Color(0xFF2E6DA4),
                        onTap: () => _go(const GarageScreen()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: BigButton(
                        label: 'ตั้งค่า',
                        sub: 'ทดสอบการเอียง',
                        icon: Icons.settings,
                        color: const Color(0xFF4A5560),
                        onTap: () => _go(const SettingsScreen()),
                      ),
                    ),
                  ],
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
      RaceConfig(track: tracks[trackIndex], playerCar: car, playerLevels: p.levelsFor(car.id), modeLabel: 'Career'),
    );
    if (result == null || !mounted) return;
    final prize = careerPrize(result.playerPosition, trackIndex, car.carClass);
    final bonus = driftBonus(result.driftScore);
    p.money += prize + bonus;
    Game.save();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ResultsScreen(
        result: result,
        lines: [('เงินรางวัลอันดับ ${result.playerPosition}', prize), ('โบนัส Drift Score', bonus)],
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
          Text('รถ: ${car.name} · คู่แข่ง ${car.carClass.label}: ${aiFor(car.carClass).map((a) => a.name).join(', ')}',
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 10),
          for (var i = 0; i < tracks.length; i++) ...[
            TrackCard(
              track: tracks[i],
              index: i,
              trailing: 'ชนะได้ \$${careerPrize(1, i, car.carClass)}',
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
    return Material(
      color: card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: t.ground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.curbA, width: 3),
                ),
                alignment: Alignment.center,
                child: Text('${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 4)])),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${track.name} (${track.subtitle})',
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('พื้นผิว: ${track.surface.label} · ความยาก: ${track.difficulty}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    Text(track.feature, style: const TextStyle(color: Colors.white54, fontSize: 13)),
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
      ..['คุณ'] = 0;
    for (final a in aiFor(car.carClass)) {
      points[a.name] = 0;
    }
  }

  List<MapEntry<String, int>> get table {
    final list = points.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  int get playerRank => table.indexWhere((e) => e.key == 'คุณ') + 1;

  Future<void> _nextRace() async {
    final p = Game.profile;
    final track = tracks[raceIndex];
    final result = await runRace(
      context,
      RaceConfig(track: track, playerCar: car, playerLevels: p.levelsFor(car.id), modeLabel: 'Championship'),
    );
    if (result == null || !mounted) return;
    for (final row in result.rows) {
      final key = row.isPlayer ? 'คุณ' : row.name;
      points[key] = (points[key] ?? 0) + champPoints[(row.position - 1).clamp(0, 3)];
    }
    playerPositions.add(result.playerPosition);
    final prize = (careerPrize(result.playerPosition, raceIndex, car.carClass) * 0.6).round();
    final bonus = driftBonus(result.driftScore);
    p.money += prize + bonus;
    raceIndex++;

    final lines = <(String, int)>[
      ('เงินรางวัลสนาม', prize),
      ('โบนัส Drift Score', bonus),
    ];
    if (raceIndex >= tracks.length) {
      finished = true;
      final rank = playerRank;
      final finalBonus = (_champBonus[(rank - 1).clamp(0, 3)] * car.carClass.prizeMult).round();
      p.money += finalBonus;
      lines.add(('โบนัสจบแชมป์อันดับ $rank', finalBonus));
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
        extra: 'คะแนนแชมป์ +${champPoints[(result.playerPosition - 1).clamp(0, 3)]} (รวม ${points['คุณ']})',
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
        Text('${car.carClass.label} · รถ ${car.name}', style: const TextStyle(color: Colors.white70)),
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
            label: raceIndex == 0 ? 'เริ่ม Championship' : 'แข่งสนามที่ ${raceIndex + 1}',
            sub: tracks[raceIndex].name,
            icon: Icons.play_arrow,
            onTap: _nextRace,
          )
        else
          BigButton(label: 'เริ่ม Championship ใหม่', icon: Icons.replay, onTap: _restart),
      ],
    );
    final right = Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 16, 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(finished ? 'ผลแชมป์สุดท้าย' : 'ตารางคะแนน',
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          const Text('คะแนน 10 / 6 / 3 / 1 ตามอันดับ', style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 8),
          for (var i = 0; i < standings.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(width: 28, child: Text('${i + 1}', style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.w800))),
                  Expanded(
                    child: Text(
                      standings[i].key,
                      style: TextStyle(
                        color: standings[i].key == 'คุณ' ? accent : Colors.white,
                        fontWeight: standings[i].key == 'คุณ' ? FontWeight.w900 : FontWeight.w500,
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
              playerRank == 1 ? 'คุณคือแชมป์ ${car.carClass.label}!' : 'จบอันดับ $playerRank',
              style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 18, fontWeight: FontWeight.w900),
            ),
            if (car.carClass == CarClass.c && playerRank <= 2)
              const Text('ปลดล็อก Apex GT (Class B) แล้ว ไปซื้อที่โรงรถ', style: TextStyle(color: Colors.white70)),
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
                  Text(r.finishTime == null ? 'ยังไม่เข้าเส้น' : formatTime(r.finishTime),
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
        Text('อันดับ ${result.playerPosition}', style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 40, fontWeight: FontWeight.w900)),
        Text('Drift Score: ${result.driftScore}', style: const TextStyle(color: Colors.white, fontSize: 18)),
        Text('รอบที่ดีที่สุด: ${formatTime(result.bestLap)}', style: const TextStyle(color: Colors.white70)),
        if (extra != null) ...[const SizedBox(height: 6), Text(extra!, style: const TextStyle(color: Color(0xFF7CFF8A), fontSize: 16))],
        const SizedBox(height: 12),
        for (final l in lines)
          Text('${l.$1}: +\$${l.$2}', style: const TextStyle(color: Colors.white, fontSize: 15)),
        const Divider(color: Colors.white24),
        Text('รวม +\$$total', style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 22, fontWeight: FontWeight.w900)),
        Text('เงินทั้งหมด \$${Game.profile.money}', style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 14),
        BigButton(label: 'ต่อไป', icon: Icons.arrow_forward, onTap: () => Navigator.of(context).pop()),
      ],
    );
    return ScreenFrame(
      title: 'สรุปผลการแข่ง',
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
            color: c.id == viewing ? const Color(0xFF2A3340) : card,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => viewing = c.id),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    CarIcon(spec: c),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(
                            c.carClass.label +
                                (p.selected == c.id
                                    ? ' · กำลังใช้'
                                    : p.owned.contains(c.id)
                                        ? ' · มีแล้ว'
                                        : p.isUnlocked(c)
                                            ? ' · \$${c.price}'
                                            : ' · ล็อก'),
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

    final detail = ListView(
      padding: const EdgeInsets.fromLTRB(8, 0, 16, 16),
      children: [
        Text(car.name, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
        Text(car.description, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        StatBar('ความเร็ว', (stats.maxSpeed - 280) / 260),
        StatBar('การเลี้ยว', (stats.turnRate - 1.8) / 1.8),
        StatBar('ดริฟต์', (2.0 - stats.driftGrip) / 1.4 * 0.5 + stats.driftScore / 2.6 * 0.5),
        StatBar('Nitro', stats.nitroCapacity / 5.0, color: const Color(0xFF4FD8FF)),
        StatBar('ความทนทาน', stats.durability, color: const Color(0xFF7CFF8A)),
        const SizedBox(height: 10),
        if (!owned)
          BigButton(
            label: unlocked ? 'ซื้อ \$${car.price}' : 'ล็อก',
            sub: unlocked
                ? (p.money >= car.price ? null : 'เงินไม่พอ')
                : 'ต้องจบอันดับ 1–2 ใน Championship Class C',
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
            label: 'ใช้รถคันนี้',
            icon: Icons.check,
            onTap: () => setState(() {
              p.selected = car.id;
              Game.save();
            }),
          )
        else
          const Text('✓ กำลังใช้คันนี้', style: TextStyle(color: Color(0xFF7CFF8A), fontSize: 16, fontWeight: FontWeight.w800)),
        if (owned) ...[
          const SizedBox(height: 14),
          Text('อัปเกรด (สูงสุด ${car.maxUpgrade} ระดับต่ออย่าง)',
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final u in Upgrade.values) _upgradeRow(car, u, levels),
        ],
      ],
    );

    return ScreenFrame(
      title: 'โรงรถ',
      actions: [MoneyChip(p.money)],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [SizedBox(width: 260, child: list), Expanded(child: detail)],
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

class CarIcon extends StatelessWidget {
  const CarIcon({super.key, required this.spec});
  final CarSpec spec;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: spec.isTruck ? 56 : 46,
            height: spec.isTruck ? 26 : 22,
            decoration: BoxDecoration(
              color: spec.isTruck ? const Color(0xFFDADADA) : spec.color,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          if (spec.isTruck)
            Positioned(right: 0, child: Container(width: 20, height: 24, decoration: BoxDecoration(color: spec.color, borderRadius: BorderRadius.circular(5))))
          else
            Container(width: 44, height: 4, color: spec.accent),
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
  late final ticker = createTicker(_tick)..start();
  Duration _last = Duration.zero;
  TiltReading reading = const TiltReading(0, 0, 0, 0, 0);
  double steer = 0;

  void _tick(Duration e) {
    final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    reading = Browser.readTilt();
    final p = Game.profile;
    steer = steering.update(
      x: reading.x,
      y: reading.y,
      z: reading.z,
      angle: reading.angle,
      invert: p.invertSteer,
      sensitivity: p.sensitivity,
      dt: dt,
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
      title: 'ตั้งค่า',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          const Text('ทดสอบการเอียง: ถือโทรศัพท์แนวนอนแล้วเอียงซ้าย–ขวาเหมือนพวงมาลัย',
              style: TextStyle(color: Colors.white, fontSize: 15)),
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
                ? 'ยังไม่ได้รับค่าจากเซนเซอร์ (บนคอมพิวเตอร์ให้ใช้ปุ่มลูกศร)'
                : 'เลี้ยว: ${steer >= 0 ? 'ขวา' : 'ซ้าย'} ${(steer.abs() * 100).round()}%  ·  '
                    'x=${reading.x.toStringAsFixed(1)} y=${reading.y.toStringAsFixed(1)} z=${reading.z.toStringAsFixed(1)} หมุนจอ=${reading.angle.round()}°',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('สลับทิศการเลี้ยว', style: TextStyle(color: Colors.white)),
            subtitle: const Text('เปิดถ้าเอียงขวาแล้วแถบวิ่งไปซ้าย', style: TextStyle(color: Colors.white54)),
            value: p.invertSteer,
            onChanged: (v) {
              p.invertSteer = v;
              Game.save();
            },
          ),
          ListTile(
            title: Text('ความไวการเอียง: ${p.sensitivity.toStringAsFixed(1)}x', style: const TextStyle(color: Colors.white)),
            subtitle: Slider(
              value: p.sensitivity,
              min: 0.6,
              max: 1.8,
              divisions: 12,
              onChanged: (v) {
                p.sensitivity = v;
                Game.save();
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'วิธีควบคุม: รถเร่งเอง · เอียงเพื่อเลี้ยว · กดปุ่มขวาค้างตอนเลี้ยว = ดริฟต์, ไม่เลี้ยว = เบรก · ปุ่มซ้าย = Nitro\n'
            'คีย์บอร์ด: ← → เลี้ยว, Space เบรก/ดริฟต์, Shift Nitro',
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
                    title: const Text('ล้างความคืบหน้า?'),
                    content: const Text('เงิน รถ และอัปเกรดทั้งหมดจะหายไป'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ยกเลิก')),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ล้าง')),
                    ],
                  ),
                );
                if (ok == true) {
                  Game.reset();
                  setState(() {});
                }
              },
              child: const Text('ล้างความคืบหน้าทั้งหมด', style: TextStyle(color: Colors.redAccent)),
            ),
          ),
        ],
      ),
    );
  }
}
