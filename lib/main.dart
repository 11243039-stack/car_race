import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'data/cars.dart';
import 'data/tracks.dart';
import 'game/race_screen.dart';
import 'game/race_setup.dart';
import 'platform/browser.dart';
import 'ui/common.dart';
import 'ui/screens.dart';

void main() {
  Game.load();
  runApp(const CircuitRushApp());
}

class CircuitRushApp extends StatelessWidget {
  const CircuitRushApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Circuit Rush',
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

/// `?demo=harbor` (or coastal/desert) opens a race where the AI drives.
Widget? _demoRace() {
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
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('PROJECT', style: TextStyle(color: Colors.white54, fontSize: 18, letterSpacing: 8, fontWeight: FontWeight.w700)),
                const Text('CIRCUIT RUSH',
                    style: TextStyle(color: accent, fontSize: 54, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, height: 1)),
                const SizedBox(height: 28),
                Text(
                  _status ?? 'Tap to start',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                const Text('Hold your phone in landscape · Tilt to steer', style: TextStyle(color: Colors.white54)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
