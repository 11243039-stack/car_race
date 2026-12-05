import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../platform/browser.dart';
import 'common.dart';

/// Enter/exit full screen. Hidden when already running from the Home Screen.
/// On iPhone (no full-screen API for web pages) it explains Add to Home Screen.
class FullscreenButton extends StatefulWidget {
  const FullscreenButton({super.key});

  @override
  State<FullscreenButton> createState() => _FullscreenButtonState();
}

class _FullscreenButtonState extends State<FullscreenButton> {
  late FullscreenInfo info = Browser.fullscreenInfo();
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    // Pick up changes made outside the button (e.g. Esc or system gestures).
    _poll = Timer.periodic(const Duration(milliseconds: 600), (_) {
      final now = Browser.fullscreenInfo();
      if (now.active != info.active || now.standalone != info.standalone) setState(() => info = now);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _tap() {
    if (info.supported) {
      Browser.toggleFullscreen();
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => info = Browser.fullscreenInfo());
      });
    } else {
      showDialog<void>(context: context, builder: (_) => const _HomeScreenHelp());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (info.standalone) return const SizedBox.shrink();
    final active = info.active;
    return Material(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: _tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(active ? Icons.fullscreen_exit : Icons.fullscreen, color: Colors.white, size: 24),
              const SizedBox(width: 6),
              Text(active ? 'Exit full screen' : 'Full screen',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeScreenHelp extends StatelessWidget {
  const _HomeScreenHelp();

  @override
  Widget build(BuildContext context) {
    const step = TextStyle(color: Colors.white, fontSize: 16, height: 1.5);
    return AlertDialog(
      backgroundColor: card,
      title: const Text('Full screen on iPhone', style: TextStyle(color: Color(0xFFFFC94D), fontWeight: FontWeight.w900)),
      content: const SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Safari on iPhone does not let web pages go full screen. '
                'Add the game to your Home Screen instead and it opens full screen like an app:',
                style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
            SizedBox(height: 12),
            Text('1.  Tap the Share button (square with an arrow ↑)', style: step),
            Text('2.  Choose "Add to Home Screen"', style: step),
            Text('3.  Tap "Add"', style: step),
            Text('4.  Open Circuit Rush from its new icon', style: step),
            SizedBox(height: 12),
            Text('To leave, swipe up from the bottom like any app. Your progress is kept.',
                style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
          ],
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
    );
  }
}
