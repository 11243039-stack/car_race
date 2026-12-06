import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'data/cars.dart';
import 'data/tracks.dart';
import 'game/race_screen.dart';
import 'game/race_setup.dart';
import 'platform/browser.dart';
import 'platform/sound.dart';
import 'ui/backdrop.dart';
import 'ui/common.dart';
import 'ui/screens.dart';
import 'ui/tutorial.dart';

void main() {
  Game.load();
  Sound.setMuted(!Game.profile.soundOn);
  Sound.setMusic(Game.profile.musicOn);
  runApp(const CircuitRushApp());
}

class CircuitRushApp extends StatelessWidget {
  const CircuitRushApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tilt Rush',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
        scaffoldBackgroundColor: bg,
      ),
      home: _demoRace() ?? const SplashScreen(),
    );
  }
}

/// `?demo=harbor` (or coastal/desert) opens a race where the AI drives;
/// `?guide=0..4` opens a How to Play page and `?screen=menu|career|
/// championship|garage|settings|name` opens that screen (for screenshots).
Widget? _demoRace() {
  switch (Uri.base.queryParameters['screen']) {
    case 'menu':
      return const MenuScreen();
    case 'career':
      return const CareerScreen();
    case 'championship':
      return const ChampionshipScreen();
    case 'garage':
      return const GarageScreen();
    case 'settings':
      return const SettingsScreen();
    case 'name':
      return const _NamePreview();
  }
  final guide = int.tryParse(Uri.base.queryParameters['guide'] ?? '');
  if (guide != null) return TutorialScreen(initialPage: guide.clamp(0, 4));
  final id = Uri.base.queryParameters['demo'];
  if (id == null) return null;
  final track = tracks.firstWhere((t) => t.id == id, orElse: () => tracks.first);
  final car = carById(Uri.base.queryParameters['car'] ?? 'truck');
  return RaceScreen(
    config: RaceConfig(track: track, playerCar: car, playerLevels: const {}),
    autopilot: true,
  );
}

/// First screen. The tap here is the user gesture Safari needs before it
/// will give the page motion-sensor access.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _status;

  Future<void> _start() async {
    // Call straight away (no await before it) to stay inside the tap.
    Sound.unlock();
    final future = Browser.requestMotion();
    setState(() => _status = 'Requesting motion sensor access...\n(If no prompt appears, tap the screen again)');
    final result = await future;
    if (!mounted) return;
    if (result != 'granted' && result != 'not_needed') {
      setState(() => _status = 'Motion sensor not allowed ($result)\nYou can still play with a keyboard');
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const MenuScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _start,
        child: Stack(
          children: [
            const Positioned.fill(child: RaceBackdrop()),
            Positioned.fill(child: Container(color: Colors.black.withValues(alpha: 0.55))),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FittedBox(child: GameTitle(size: 60, center: true)),
                    const SizedBox(height: 30),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        gradient: const LinearGradient(colors: [Color(0xFFFF7A1A), Color(0xFFFF2D55)]),
                        boxShadow: const [BoxShadow(color: Color(0x88FF7A1A), blurRadius: 18)],
                      ),
                      child: Text(
                        _status ?? 'TAP TO START',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Turn your phone sideways (landscape)\ntilt the phone to steer · hold BRAKE while turning to drift',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, shadows: [Shadow(blurRadius: 6)])),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `?screen=name`: the menu with the first-time driver name dialog open.
class _NamePreview extends StatefulWidget {
  const _NamePreview();

  @override
  State<_NamePreview> createState() => _NamePreviewState();
}

class _NamePreviewState extends State<_NamePreview> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => askDriverName(context, firstTime: true));
  }

  @override
  Widget build(BuildContext context) => const MenuScreen();
}
