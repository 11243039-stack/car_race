import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../platform/browser.dart';
import '../platform/sound.dart';
import '../ui/fullscreen.dart';
import 'effects.dart';
import 'race_painter.dart';
import 'race_setup.dart';
import 'race_sim.dart';
import 'steering.dart';

/// The race itself. Pops with a [RaceResult] when the player finishes,
/// or with null if they quit.
class RaceScreen extends StatefulWidget {
  const RaceScreen({super.key, required this.config, this.autopilot = false});
  final RaceConfig config;

  /// AI drives the player's car (demo mode via ?demo=<track>).
  final bool autopilot;

  @override
  State<RaceScreen> createState() => _RaceScreenState();
}

class _RaceScreenState extends State<RaceScreen> with SingleTickerProviderStateMixin {
  late final RaceSim sim = buildRace(widget.config)
    ..autopilot = widget.autopilot
    ..steerAssist = Game.profile.steerAssist;
  late final ui.Picture trackPicture = buildTrackPicture(sim.track);
  final camera = RaceCamera();
  final effects = Effects();
  final frame = ValueNotifier<int>(0);
  final tilt = TiltSteering();
  late final Ticker ticker;
  Duration _last = Duration.zero;

  final Set<int> _brakePointers = {};
  final Set<int> _leftPointers = {};
  final Set<int> _rightPointers = {};
  double _buttonSteer = 0;
  bool _portrait = false;

  // Sound bookkeeping.
  int _lastCount = 0;
  bool _goPlayed = false;
  bool _finishPlayed = false;
  bool _wasNitro = false;
  int _lastEvent = 0;
  double _lastCrash = -1;
  bool _paused = false;
  bool _hasTilt = false;

  // Gesture counters from the sensors (null until the first reading).
  int? _shakes;
  int? _flicks;
  bool _flickHold = false;
  int? _hideSeen;
  double _flickTime = 0;
  double _finishDelay = 0;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    Sound.setEngine(Sound.resolveEngine(Game.profile.engineSound, widget.config.playerCar.id));
    if (!widget.autopilot) {
      Browser.keepAwake(true);
      Sound.musicVolume(Sound.raceMusic);
    }
    camera
      ..mode = widget.autopilot ? 'track' : Game.profile.cameraMode
      ..track = sim.track;
    // Demo only: ?skip=<seconds> fast-forwards the race (for screenshots).
    final skip = widget.autopilot ? double.tryParse(Uri.base.queryParameters['skip'] ?? '') : null;
    if (skip != null) {
      for (var t = 0.0; t < skip; t += 1 / 60) {
        sim.step(1 / 60);
        camera.follow(sim.player, 1 / 60);
      }
    }
    camera.follow(sim.player, 0, snap: skip == null);
    ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    Browser.keepAwake(false);
    if (!widget.autopilot) Sound.musicVolume(Sound.menuMusic);
    Sound.stop();
    ticker.dispose();
    frame.dispose();
    trackPicture.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    // Left the game (home button, call, lock screen): pause the race.
    final hidden = Browser.hideCount();
    if (_hideSeen != null && hidden != _hideSeen && !widget.autopilot && !sim.finished && !_paused) {
      setState(() => _paused = true);
    }
    _hideSeen = hidden;
    if (_paused || _portrait) {
      Sound.stop();
      return;
    }

    _readInput(dt);
    sim.step(dt);
    _audio();
    effects.update(dt, sim);
    camera.follow(sim.player, dt);

    if (sim.finished && !_popped) {
      _finishDelay += dt;
      if (_finishDelay > 1.8) {
        _popped = true;
        Navigator.of(context).pop(RaceResult.fromSim(sim));
        return;
      }
    }
    frame.value++;
  }

  void _audio() {
    final p = sim.player;
    if (sim.finished) {
      if (!_finishPlayed) {
        _finishPlayed = true;
        Sound.stop();
        Sound.play('finish');
      }
      return;
    }
    if (!sim.started) {
      final n = sim.countdown.ceil();
      if (n != _lastCount && n >= 1 && n <= 3) Sound.play('beep');
      _lastCount = n;
    } else if (!_goPlayed) {
      _goPlayed = true;
      Sound.play('go');
    }

    final ratio = (p.speed / p.stats.maxSpeed).clamp(0.0, 1.3) / 1.3;
    Sound.engine(ratio, nitro: p.nitroActive, on: true);
    final sliding = p.drifting ? (p.slip / 0.6).clamp(0.35, 1.0) : (p.slip > 0.35 && p.speed > 90 ? 0.35 : 0.0);
    Sound.skid(sliding);

    if (p.nitroActive && !_wasNitro) Sound.play('nitro');
    _wasNitro = p.nitroActive;

    // Crashes near the player (sim.impacts is drained by the effects later).
    for (final at in sim.impacts) {
      final d = (at - p.pos).distance;
      if (d < 350 && sim.time - _lastCrash > 0.15) {
        _lastCrash = sim.time;
        Sound.play('crash', (1 - d / 350).clamp(0.25, 1.0));
      }
    }

    final fresh = (sim.eventCount - _lastEvent).clamp(0, sim.events.length);
    for (final e in sim.events.sublist(sim.events.length - fresh)) {
      if (e.text == '+NITRO') {
        Sound.play('pickup');
      } else if (e.text.startsWith('LAP') || e.text == 'FINAL LAP') {
        Sound.play('lap');
      } else if (e.text.contains('DRIFT')) {
        Sound.play('score');
      } else if (e.text == 'COMBO LOST') {
        Sound.play('lost');
      }
    }
    _lastEvent = sim.eventCount;
  }

  void _readInput(double dt) {
    final p = sim.player;
    final r = Browser.readTilt();
    _hasTilt = r.count > 0;
    var steer = tilt.update(
      x: r.x,
      y: r.y,
      z: r.z,
      angle: r.angle,
      invert: Game.profile.invertSteer,
      sensitivity: Game.profile.sensitivity,
      dt: dt,
      // Whatever angle the phone is held at during the countdown = straight.
      calibrate: !sim.started,
    );

    if (!Game.profile.tiltControl || !_hasTilt) steer = 0;

    // On-screen buttons and keyboard: ramp in quickly, release faster.
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    final buttons = _showButtons;
    final left = (buttons && _leftPointers.isNotEmpty) || keys.contains(LogicalKeyboardKey.arrowLeft) || keys.contains(LogicalKeyboardKey.keyA);
    final right = (buttons && _rightPointers.isNotEmpty) || keys.contains(LogicalKeyboardKey.arrowRight) || keys.contains(LogicalKeyboardKey.keyD);
    final target = (right ? 1.0 : 0.0) - (left ? 1.0 : 0.0);
    final rate = target == 0 ? 10.0 : 6.0;
    _buttonSteer += (target - _buttonSteer).clamp(-rate * dt, rate * dt);
    if (left || right || _buttonSteer.abs() > 0.01) steer = _buttonSteer;

    // Sensor gestures: shake = Nitro; flick while turning = drift (acts like
    // holding BRAKE/DRIFT for as long as the drift and the turn last).
    final prof = Game.profile;
    if (_shakes != null && r.shakes > _shakes! && prof.shakeNitro && sim.started) p.nitroRequest = true;
    _shakes = r.shakes;
    if (_flicks != null && r.flicks > _flicks! && prof.flickDrift && sim.started && steer.abs() > 0.25) {
      _flickHold = true;
      _flickTime = 0;
    }
    _flicks = r.flicks;
    if (_flickHold) {
      _flickTime += dt;
      final keep = _flickTime < 0.35 || (p.drifting && steer.abs() > 0.12 && _flickTime < 3.0);
      if (!keep) _flickHold = false;
    }

    p.steer = steer;
    p.brake = _flickHold ||
        _brakePointers.isNotEmpty ||
        keys.contains(LogicalKeyboardKey.space) ||
        keys.contains(LogicalKeyboardKey.arrowDown) ||
        keys.contains(LogicalKeyboardKey.keyS);
    if (keys.contains(LogicalKeyboardKey.shiftLeft) ||
        keys.contains(LogicalKeyboardKey.keyN) ||
        keys.contains(LogicalKeyboardKey.arrowUp)) {
      p.nitroRequest = true;
    }
  }

  /// ◀ ▶ buttons: when turned on in Settings, when tilt is off, or when the
  /// device has no tilt sensor (e.g. a computer).
  bool get _showButtons => Game.profile.buttonControl || !Game.profile.tiltControl || !_hasTilt;

  void _quit() {
    if (_popped) return;
    _popped = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _portrait = size.height > size.width;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: RacePainter(sim: sim, camera: camera, trackPicture: trackPicture, effects: effects, repaint: frame),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              child: ValueListenableBuilder<int>(
                valueListenable: frame,
                builder: (context, _, _) => _hud(context),
              ),
            ),
          ),
          if (_portrait) const _RotateOverlay(),
          if (_paused) _pauseOverlay(),
        ],
      ),
    );
  }

  Widget _hud(BuildContext context) {
    final p = sim.player;
    final pos = sim.positionOf(p);
    final lap = sim.currentLap(p);
    final kmh = (p.speed * 0.6).round();
    final nitroFrac = (p.nitro / p.stats.nitroCapacity).clamp(0.0, 1.0);
    final recent = sim.events.where((e) => sim.time - e.time < 1.6).toList();

    return Stack(
      children: [
        // Position and lap.
        Positioned(
          left: 12,
          top: 8,
          child: _panel(Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('P$pos', style: _hudText(34, FontWeight.w900)),
              Text('/${sim.cars.length}', style: _hudText(16, FontWeight.w600)),
              const SizedBox(width: 14),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('LAP $lap/${sim.laps}', style: _hudText(18, FontWeight.w800)),
              ),
            ],
          )),
        ),
        // Time + minimap + pause.
        Positioned(
          right: 12,
          top: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _panel(Text(formatTime(sim.time), style: _hudText(18, FontWeight.w700))),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _paused = true),
                    child: _panel(const Icon(Icons.pause, color: Colors.white, size: 22)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 130,
                height: 86,
                child: CustomPaint(painter: MinimapPainter(sim: sim, repaint: frame)),
              ),
            ],
          ),
        ),
        // Drift meter and race messages.
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Column(
              children: [
                if (p.drifting && p.driftChunk > 1)
                  _panel(
                    Text(
                      'DRIFT ${p.driftChunk.round()}${p.combo > 1 ? '  x${p.combo}' : ''}',
                      style: _hudText(22, FontWeight.w900, color: const Color(0xFFFFC94D)),
                    ),
                  )
                else if (p.combo > 1)
                  _panel(Text('COMBO x${p.combo}', style: _hudText(16, FontWeight.w800, color: const Color(0xFFFFC94D)))),
                const SizedBox(height: 6),
                for (final e in recent)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(e.text, style: _hudText(20, FontWeight.w900, color: e.color)),
                  ),
              ],
            ),
          ),
        ),
        // Compact speedometer, bottom centre (below the car).
        Positioned(
          left: 0,
          right: 0,
          bottom: 4,
          child: IgnorePointer(
            child: Center(
              child: SizedBox(
              width: 116,
              height: 76,
              child: CustomPaint(
                painter: SpeedGaugePainter(
                  speed: (p.speed / (p.stats.maxSpeed * p.stats.nitroBoost)).clamp(0.0, 1.0),
                  nitro: nitroFrac,
                  nitroActive: p.nitroActive,
                ),
                child: Padding(
                  padding: const EdgeInsets.only(top: 26),
                  child: Column(
                    children: [
                      Text('$kmh', style: _hudText(22, FontWeight.w900)),
                      Text('KM/H', style: _hudText(9, FontWeight.w700, color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
            ),
          ),
        ),
        // Steering buttons (left thumb).
        if (_showButtons)
          Positioned(
            left: 16,
            bottom: 16,
            child: Row(
              children: [
                _holdButton(_leftPointers, Icons.arrow_back_ios_new),
                const SizedBox(width: 14),
                _holdButton(_rightPointers, Icons.arrow_forward_ios),
              ],
            ),
          ),
        // Nitro button: beside brake when the steering buttons are shown,
        // otherwise bottom-left as in the design document.
        Positioned(
          right: _showButtons ? 136 : null,
          left: _showButtons ? null : 16,
          bottom: 16,
          child: Listener(
            onPointerDown: (_) => p.nitroRequest = true,
            child: _roundButton(
              'NITRO',
              p.nitroActive ? Colors.white : const Color(0xFF1B9CFC),
              p.nitro > 0.15 * p.stats.nitroCapacity || p.nitroActive,
              nitroFrac,
              size: 88,
            ),
          ),
        ),
        // Brake / drift button (right).
        Positioned(
          right: 16,
          bottom: 16,
          child: Listener(
            onPointerDown: (e) => _brakePointers.add(e.pointer),
            onPointerUp: (e) => _brakePointers.remove(e.pointer),
            onPointerCancel: (e) => _brakePointers.remove(e.pointer),
            child: _roundButton(
              p.drifting ? 'DRIFT' : 'BRAKE\nDRIFT',
              p.drifting ? const Color(0xFFFFC94D) : const Color(0xFFE74C3C),
              true,
              _brakePointers.isNotEmpty ? 1 : 0,
            ),
          ),
        ),
        if (!sim.started) Center(child: _countdown()),
        if (sim.started && sim.time < 0.8 && !sim.finished)
          Center(child: Text('GO!', style: _hudText(90, FontWeight.w900, color: const Color(0xFF7CFF8A)))),
        if (sim.finished)
          Center(
            child: _panel(Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('FINISH', style: _hudText(56, FontWeight.w900)),
                Text('Position $pos', style: _hudText(26, FontWeight.w800, color: const Color(0xFFFFC94D))),
              ],
            )),
          ),
        if (Game.profile.tiltControl && _hasTilt && !sim.started)
          Positioned(
            left: 0,
            right: 0,
            top: 64,
            child: IgnorePointer(
              child: Center(
                child: _panel(Text(
                  'Hold the phone the way you like: that angle = straight ahead',
                  style: _hudText(13, FontWeight.w600),
                )),
              ),
            ),
          ),
        if (Game.profile.tiltControl && !_hasTilt && sim.time < 8)
          Positioned(
            left: 0,
            right: 0,
            top: 64,
            child: IgnorePointer(
              child: Center(
                child: _panel(Text(
                  'No tilt sensor found: steer with the ◀ ▶ buttons',
                  style: _hudText(13, FontWeight.w600),
                )),
              ),
            ),
          ),
      ],
    );
  }

  Widget _countdown() {
    final n = sim.countdown.ceil().clamp(1, 3);
    return Text('$n', style: _hudText(110, FontWeight.w900, color: const Color(0xFFFFC94D)));
  }

  /// A steering button that stays pressed while a finger is on it.
  Widget _holdButton(Set<int> pointers, IconData icon) {
    final down = pointers.isNotEmpty;
    return Listener(
      onPointerDown: (e) => pointers.add(e.pointer),
      onPointerUp: (e) => pointers.remove(e.pointer),
      onPointerCancel: (e) => pointers.remove(e.pointer),
      child: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.4),
            colors: [Colors.white.withValues(alpha: down ? 0.6 : 0.3), Colors.white.withValues(alpha: down ? 0.35 : 0.12)],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: down ? 1 : 0.7), width: 3),
          boxShadow: down ? const [BoxShadow(color: Color(0x88FFFFFF), blurRadius: 16)] : null,
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: Colors.white, size: 40, shadows: const [Shadow(blurRadius: 4)]),
      ),
    );
  }

  Widget _roundButton(String label, Color color, bool enabled, double fill, {double size = 104}) {
    final d = size;
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: [
            Color.lerp(color, Colors.white, 0.35)!.withValues(alpha: enabled ? 0.55 + 0.3 * fill : 0.15),
            color.withValues(alpha: enabled ? 0.35 + 0.3 * fill : 0.1),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: enabled ? 0.85 : 0.3), width: 3),
        boxShadow: enabled ? [BoxShadow(color: color.withValues(alpha: 0.35 + 0.3 * fill), blurRadius: 16)] : null,
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: _hudText(16, FontWeight.w900, color: Colors.white.withValues(alpha: enabled ? 1 : 0.5)),
      ),
    );
  }

  /// Quick tilt tuning in the pause menu: try a value, resume, feel it.
  Widget _tiltTuner() {
    final p = Game.profile;
    void change(double d) {
      setState(() => p.sensitivity = ((p.sensitivity + d) * 10).round().clamp(6, 18) / 10);
      Game.save();
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton(onPressed: p.sensitivity > 0.6 ? () => change(-0.1) : null, child: const Text('− Softer')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Tilt ${p.sensitivity.toStringAsFixed(1)}x\nfull turn at ${TiltSteering.fullLockAt(p.sensitivity).toStringAsFixed(0)}°',
            textAlign: TextAlign.center,
            style: _hudText(14, FontWeight.w700),
          ),
        ),
        OutlinedButton(onPressed: p.sensitivity < 1.8 ? () => change(0.1) : null, child: const Text('Sharper +')),
      ],
    );
  }

  Widget _pauseOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Paused', style: _hudText(34, FontWeight.w900)),
            const SizedBox(height: 12),
            if (Game.profile.tiltControl) ...[
              _tiltTuner(),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: () => setState(() => _paused = false),
              child: const Padding(padding: EdgeInsets.all(10), child: Text('Resume', style: TextStyle(fontSize: 18))),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _quit,
              child: const Padding(padding: EdgeInsets.all(10), child: Text('Quit race', style: TextStyle(fontSize: 16))),
            ),
            const SizedBox(height: 16),
            const FullscreenButton(),
          ],
        ),
      ),
    );
  }
}

Widget _panel(Widget child) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Colors.black.withValues(alpha: 0.6), const Color(0xFF1B2A44).withValues(alpha: 0.45)]),
        borderRadius: BorderRadius.circular(10),
        border: const Border(left: BorderSide(color: Color(0xFFFF7A1A), width: 3)),
      ),
      child: child,
    );

TextStyle _hudText(double size, FontWeight w, {Color color = Colors.white}) => TextStyle(
      fontSize: size,
      fontWeight: w,
      color: color,
      height: 1.05,
      shadows: const [Shadow(blurRadius: 4, color: Colors.black)],
    );

class _RotateOverlay extends StatelessWidget {
  const _RotateOverlay();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: const Color(0xEE101418),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(angle: math.pi / 2, child: const Icon(Icons.stay_current_portrait, size: 80, color: Colors.white)),
            const SizedBox(height: 16),
            const Text(
              'Turn your phone sideways (landscape) to race',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Arc speedometer; the inner ring shows the nitro gauge.
class SpeedGaugePainter extends CustomPainter {
  SpeedGaugePainter({required this.speed, required this.nitro, required this.nitroActive});
  final double speed;
  final double nitro;
  final bool nitroActive;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.72);
    final r = size.width * 0.44;
    const start = math.pi * 0.8;
    const sweep = math.pi * 1.4;
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x66000000);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), start, sweep, false, bg);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      sweep * speed,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.sweep(
          c,
          const [Color(0xFF7CFF8A), Color(0xFFFFC94D), Color(0xFFFF4D4D)],
          const [0.0, 0.5, 1.0],
          TileMode.clamp,
          start,
          start + sweep,
        ),
    );
    final ri = r - 10;
    canvas.drawArc(Rect.fromCircle(center: c, radius: ri), start, sweep, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x55000000));
    if (nitro > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: ri), start, sweep * nitro, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..color = nitroActive ? Colors.white : const Color(0xFF4FD8FF));
    }
  }

  @override
  bool shouldRepaint(covariant SpeedGaugePainter old) =>
      old.speed != speed || old.nitro != nitro || old.nitroActive != nitroActive;
}
