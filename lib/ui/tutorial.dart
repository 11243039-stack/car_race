import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/cars.dart';
import '../game/race_painter.dart';
import '../game/steering.dart';
import '../platform/browser.dart';
import 'common.dart';

/// Short illustrated guide: how to hold the phone, steer, drift and use Nitro.
/// Shown once before the first race and from the menu any time.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, this.firstTime = false, this.initialPage = 0});

  final int initialPage;

  /// Before the first race: the last button says "Let's race".
  final bool firstTime;

  /// Shows the guide once (before the first race). Returns when it closes.
  static Future<void> showOnce(BuildContext context) async {
    final p = Game.profile;
    if (p.seenStory.contains('tutorial')) return;
    p.seenStory.add('tutorial');
    Game.save();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TutorialScreen(firstTime: true)));
  }

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _Page {
  const _Page(this.title, this.lines);
  final String title;
  final List<String> lines;
}

const _pages = [
  _Page('Hold it like a steering wheel', [
    'Hold the phone sideways with both hands.',
    'Turn it a little to steer: about 14° is a full turn.',
    'The angle you hold during the 3-2-1 countdown counts as straight.',
    'Level the phone and the car straightens along the road.',
    'Try it now: the car on the left follows your phone.',
  ]),
  _Page('Gas is automatic. Brake = drift', [
    'The car accelerates by itself.',
    'BRAKE / DRIFT button, right thumb:',
    '•  hold it while turning = drift (slide through the corner)',
    '•  hold it while going straight = brake',
    'Or flick: while turning, quickly tip the top edge of the phone toward you to start a drift.',
  ]),
  _Page('Drift Score and Combo', [
    'Long, smooth drifts score points.',
    'Chain drifts one after another for a combo, up to x5.',
    'Hitting a wall loses the combo.',
    'In Career, your Drift Score adds bonus money.',
  ]),
  _Page('Nitro', [
    'Drifting fills the Nitro gauge.',
    'Blue pickups on the track add more.',
    'Tap NITRO (left thumb) or shake the phone for a burst of speed: best on straights.',
  ]),
  _Page('Make it yours', [
    'Pause (top-right) → Softer / Sharper to tune the tilt mid-race.',
    'SETTINGS: left/right steering buttons, steering assist, shake and flick, camera, engine sound.',
    'Garage: turn around with the phone to see your car from every side (compass).',
    'Fast laps win bronze, silver and gold medals on each track.',
    'Beat the champion of the top class to finish your Career.',
  ]),
];

class _TutorialScreenState extends State<TutorialScreen> with SingleTickerProviderStateMixin {
  late final controller = PageController(initialPage: widget.initialPage);
  final steering = TiltSteering();
  late final Ticker ticker;
  Duration _last = Duration.zero;
  double time = 0;
  double steer = 0;
  bool live = false;
  late int page = widget.initialPage;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(_tick)..start();
  }

  void _tick(Duration e) {
    final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    time += dt;
    final r = Browser.readTilt();
    live = r.count > 0 && Game.profile.tiltControl;
    if (live) {
      final p = Game.profile;
      steer = steering.update(
        x: r.x,
        y: r.y,
        z: r.z,
        angle: r.angle,
        invert: p.invertSteer,
        sensitivity: p.sensitivity,
        dt: dt,
        calibrate: time < 1.0,
      );
    } else {
      steer = math.sin(time * 1.6) * 0.8; // demo motion without a sensor
    }
    setState(() {});
  }

  @override
  void dispose() {
    ticker.dispose();
    controller.dispose();
    super.dispose();
  }

  void _goTo(int i) => controller.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final last = page == _pages.length - 1;
    return ScreenFrame(
      title: 'HOW TO PLAY',
      actions: [
        if (!last)
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Skip')),
      ],
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: controller,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => page = i),
              itemBuilder: (context, i) => _pageBody(i),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: page > 0
                      ? TextButton.icon(onPressed: () => _goTo(page - 1), icon: const Icon(Icons.chevron_left), label: const Text('Back'))
                      : null,
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == page ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == page ? accent : Colors.white24,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 140,
                  child: FilledButton(
                    onPressed: last ? () => Navigator.of(context).pop() : () => _goTo(page + 1),
                    child: Text(last ? (widget.firstTime ? "LET'S RACE" : 'DONE') : 'NEXT'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageBody(int i) {
    final pg = _pages[i];
    final art = CustomPaint(painter: _ArtPainter(i, time, steer), size: Size.infinite);
    final text = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pg.title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        for (final l in pg.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(l, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.3)),
          ),
        if (i == 0)
          Text(
            live
                ? 'Your tilt: ${steering.angleDeg.toStringAsFixed(0)}°  →  steer ${steer >= 0 ? 'right' : 'left'} ${(steer.abs() * 100).round()}%'
                : 'No tilt sensor here (demo motion)',
            style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 14, fontWeight: FontWeight.w700),
          ),
      ],
    );
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > c.maxHeight * 1.3;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: wide
            ? Row(children: [Expanded(flex: 5, child: art), const SizedBox(width: 20), Expanded(flex: 6, child: SingleChildScrollView(child: text))])
            : Column(children: [SizedBox(height: c.maxHeight * 0.4, child: art), Expanded(child: SingleChildScrollView(child: text))]),
      );
    });
  }
}

/// Simple animated illustrations, one per page.
class _ArtPainter extends CustomPainter {
  _ArtPainter(this.page, this.time, this.steer);
  final int page;
  final double time;
  final double steer;

  CarSpec get _car => carById('comet');

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(4), const Radius.circular(16)), Paint()..color = card);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect.deflate(4), const Radius.circular(16)));
    switch (page) {
      case 0:
        _steer(canvas, size);
      case 1:
        _drift(canvas, size, showButton: true);
      case 2:
        final ring = _drift(canvas, size, showButton: false);
        _badge(canvas, ring, 'DRIFT +${(120 + (time * 90) % 400).round()}', 'COMBO x${1 + (time / 1.5).floor() % 5}');
      case 3:
        _nitro(canvas, size);
      default:
        _tune(canvas, size);
    }
    canvas.restore();
  }

  void _road(Canvas canvas, Size size, {double bend = 0}) {
    final w = size.width * 0.42;
    final path = Path()
      ..moveTo(size.width / 2 - w / 2, size.height)
      ..quadraticBezierTo(size.width / 2 - w / 2 + bend, size.height * 0.4, size.width / 2 - w / 2 + bend * 1.6, 0)
      ..lineTo(size.width / 2 + w / 2 + bend * 1.6, 0)
      ..quadraticBezierTo(size.width / 2 + w / 2 + bend, size.height * 0.4, size.width / 2 + w / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF3B4048));
    final dash = Paint()
      ..color = Colors.white54
      ..strokeWidth = 3;
    for (var y = -40.0 + (time * 160) % 40; y < size.height; y += 40) {
      final t = 1 - y / size.height;
      final x = size.width / 2 + bend * (t * t * 1.6 + 2 * t * (1 - t) * 0.6);
      canvas.drawLine(Offset(x, y), Offset(x, y + 18), dash);
    }
  }

  void _drawCar(Canvas canvas, Offset at, double heading, double scale, {bool nitro = false, bool braking = false}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(heading);
    canvas.scale(scale);
    paintCar(canvas, _car, nitro: nitro, braking: braking, time: time, headlights: false);
    canvas.restore();
  }

  // Page 1: phone turning like a wheel, car turning with it.
  void _steer(Canvas canvas, Size size) {
    _road(canvas, size, bend: steer * size.width * 0.18);
    final s = size.shortestSide;
    _drawCar(canvas, Offset(size.width / 2 + steer * size.width * 0.08, size.height * 0.72), -math.pi / 2 + steer * 0.5, s / 260);

    // Phone held sideways, turning with the steer value.
    canvas.save();
    canvas.translate(size.width / 2, size.height * 0.34);
    canvas.rotate(steer * 14 * math.pi / 180 * 1.6);
    final pw = s * 0.5, ph = s * 0.24;
    final phone = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: pw, height: ph), Radius.circular(ph * 0.18));
    canvas.drawRRect(phone, Paint()..color = const Color(0xFF15181D));
    canvas.drawRRect(phone, Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: pw * 0.82, height: ph * 0.72), const Radius.circular(6)),
        Paint()..color = accent.withValues(alpha: 0.35));
    // Thumbs.
    final thumb = Paint()..color = const Color(0xFFE8B98F);
    canvas.drawCircle(Offset(-pw / 2 - 4, ph * 0.1), ph * 0.22, thumb);
    canvas.drawCircle(Offset(pw / 2 + 4, ph * 0.1), ph * 0.22, thumb);
    canvas.restore();

    // Turn arrows.
    final arrow = Paint()
      ..color = const Color(0xFFFFC94D).withValues(alpha: 0.4 + 0.6 * steer.abs())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final r = s * 0.32;
    final c = Offset(size.width / 2, size.height * 0.34);
    final start = steer >= 0 ? -math.pi / 2 - 0.9 : -math.pi / 2 + 0.2;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), start, 0.7, false, arrow);
  }

  // Pages 2-3: car sliding through a corner with smoke.
  /// Returns the ring centre.
  Offset _drift(Canvas canvas, Size size, {required bool showButton}) {
    final s = size.shortestSide;
    final c = Offset(size.width * 0.45, size.height * 0.62);
    final r = s * 0.36;
    canvas.drawCircle(c, r + s * 0.12, Paint()..color = const Color(0xFF3B4048));
    canvas.drawCircle(c, r - s * 0.12, Paint()..color = card);
    final a = -math.pi / 2 + math.sin(time * 0.9) * 0.9;
    final pos = c + Offset(math.cos(a), math.sin(a)) * r;
    // Smoke trail.
    for (var k = 1; k <= 7; k++) {
      final b = a - k * 0.12;
      final p = c + Offset(math.cos(b), math.sin(b)) * (r + k * 1.5);
      canvas.drawCircle(p, 5.0 + k * 2.2, Paint()..color = Colors.white.withValues(alpha: 0.16 - k * 0.018));
    }
    _drawCar(canvas, pos, a + math.pi / 2 - 0.55, s / 300, braking: true);
    if (showButton) _button(canvas, Offset(size.width - s * 0.2, size.height - s * 0.2), s * 0.15, 'BRAKE\nDRIFT', const Color(0xFFE74C3C), pressed: true);
    return c;
  }

  void _badge(Canvas canvas, Offset c, String a, String b) {
    _text(canvas, a, c - const Offset(0, 12), 18, const Color(0xFFFFC94D));
    _text(canvas, b, c + const Offset(0, 12), 14, Colors.white);
  }

  // Page 4: pickups and the Nitro button.
  void _nitro(Canvas canvas, Size size) {
    _road(canvas, size);
    final s = size.shortestSide;
    final boost = (time % 3) > 1.8;
    for (var k = 0; k < 3; k++) {
      final y = ((time * 120 + k * 90) % (size.height + 60)) - 30;
      final p = Offset(size.width / 2 + (k - 1) * s * 0.12, y);
      final d = Path()
        ..moveTo(p.dx, p.dy - 10)
        ..lineTo(p.dx + 8, p.dy)
        ..lineTo(p.dx, p.dy + 10)
        ..lineTo(p.dx - 8, p.dy)
        ..close();
      canvas.drawPath(d, Paint()..color = const Color(0xFF4FD8FF));
    }
    _drawCar(canvas, Offset(size.width / 2, size.height * 0.7), -math.pi / 2, s / 260, nitro: boost);
    _button(canvas, Offset(s * 0.2, size.height - s * 0.2), s * 0.15, 'NITRO', const Color(0xFF1B9CFC), pressed: boost);
  }

  // Page 5: pause menu tuner.
  void _tune(Canvas canvas, Size size) {
    final s = size.shortestSide;
    _text(canvas, 'PAUSED', Offset(size.width / 2, size.height * 0.25), 24, Colors.white);
    final sens = 1.0 + 0.3 * math.sin(time);
    _text(canvas, '− Softer     Tilt ${sens.toStringAsFixed(1)}x     Sharper +', Offset(size.width / 2, size.height * 0.48), 15, const Color(0xFFFFC94D));
    _text(canvas, 'full turn at ${(14 / sens).round()}°', Offset(size.width / 2, size.height * 0.58), 13, Colors.white70);
    final pc = Offset(size.width / 2, size.height * 0.8);
    _button(canvas, pc, s * 0.09, '', const Color(0xFF4A5560));
    final bar = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromCenter(center: pc - Offset(s * 0.022, 0), width: s * 0.025, height: s * 0.07), bar);
    canvas.drawRect(Rect.fromCenter(center: pc + Offset(s * 0.022, 0), width: s * 0.025, height: s * 0.07), bar);
  }

  void _button(Canvas canvas, Offset c, double r, String label, Color color, {bool pressed = false}) {
    canvas.drawCircle(c, r * (pressed ? 0.94 : 1), Paint()..color = color.withValues(alpha: pressed ? 1 : 0.8));
    canvas.drawCircle(c, r, Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    _text(canvas, label, c, r * 0.32, Colors.white);
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w900, height: 1.1)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _ArtPainter old) => true;
}
