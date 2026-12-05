import 'package:material_ui/material_ui.dart';

const accent = Color(0xFFFF7A1A);
const bg = Color(0xFF12161C);
const card = Color(0xFF1D232C);

Color shade(Color c, double amount) =>
    amount >= 0 ? Color.lerp(c, Colors.white, amount)! : Color.lerp(c, Colors.black, -amount)!;

/// Dark blue-to-black backdrop with a diagonal accent glow.
const screenGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF1B2A44), Color(0xFF12161C), Color(0xFF2A1408)],
  stops: [0, 0.55, 1],
);

class ScreenFrame extends StatelessWidget {
  const ScreenFrame({super.key, required this.title, required this.child, this.actions = const [], this.showBack = true});
  final String title;
  final Widget child;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: Container(
        decoration: const BoxDecoration(gradient: screenGradient),
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 54,
                child: Row(
                  children: [
                    if (showBack)
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).maybePop(),
                      )
                    else
                      const SizedBox(width: 16),
                    Container(width: 5, height: 26, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 10),
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 1)),
                    const Spacer(),
                    ...actions,
                    const SizedBox(width: 12),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// "CIRCUIT RUSH" with a hot gradient.
class GameTitle extends StatelessWidget {
  const GameTitle({super.key, this.size = 48, this.center = false});
  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text('PROJECT',
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: size * 0.34,
                letterSpacing: size * 0.18,
                fontWeight: FontWeight.w800,
                shadows: const [Shadow(blurRadius: 8)])),
        ShaderMask(
          shaderCallback: (r) => const LinearGradient(
            colors: [Color(0xFFFFE066), Color(0xFFFF7A1A), Color(0xFFFF2D55)],
          ).createShader(r),
          child: Padding(
            // Room for the italic overhang so the gradient covers it.
            padding: EdgeInsets.only(right: size * 0.18),
            child: Text(
            'CIRCUIT RUSH',
            style: TextStyle(
              color: Colors.white,
              fontSize: size,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
              height: 1,
              shadows: const [Shadow(blurRadius: 18, color: Color(0xAAFF7A1A))],
            ),
          ),
          ),
        ),
      ],
    );
  }
}

class MoneyChip extends StatelessWidget {
  const MoneyChip(this.money, {super.key});
  final int money;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF3A2A0A), Color(0xFF1D232C)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x88FFC94D)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.monetization_on, color: Color(0xFFFFC94D), size: 20),
          const SizedBox(width: 6),
          Text('$money', style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 18, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

class BigButton extends StatelessWidget {
  const BigButton({super.key, required this.label, required this.onTap, this.sub, this.color = accent, this.icon});
  final String label;
  final String? sub;
  final VoidCallback? onTap;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final c = enabled ? color : const Color(0xFF3A414B);
    final radius = BorderRadius.circular(14);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: enabled ? [BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 14, offset: const Offset(0, 4))] : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [shade(c, 0.25), c, shade(c, -0.3)],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.2), shape: BoxShape.circle),
                      child: Icon(icon, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
                        if (sub != null) Text(sub!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class StatBar extends StatelessWidget {
  const StatBar(this.label, this.value, {super.key, this.color = accent});
  final String label;

  /// 0..1
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 92, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))),
          Expanded(
            child: Container(
              height: 9,
              decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(5)),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: value.clamp(0.02, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    gradient: LinearGradient(colors: [shade(color, -0.25), color, shade(color, 0.3)]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showStory(BuildContext context, String title, String body) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: card,
      title: Text(title, style: const TextStyle(color: Color(0xFFFFC94D), fontWeight: FontWeight.w900)),
      content: SingleChildScrollView(
        child: Text(body, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5)),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text("Let's go")),
      ],
    ),
  );
}
