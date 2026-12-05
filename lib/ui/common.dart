import 'package:material_ui/material_ui.dart';

const accent = Color(0xFFFF7A1A);
const bg = Color(0xFF12161C);
const card = Color(0xFF1D232C);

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
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: Row(
                children: [
                  if (showBack)
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).maybePop(),
                    )
                  else
                    const SizedBox(width: 16),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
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
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
      child: Text('\$ $money', style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 18, fontWeight: FontWeight.w800)),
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
    return Material(
      color: enabled ? color : const Color(0xFF3A414B),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, color: Colors.white, size: 26), const SizedBox(width: 10)],
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                    if (sub != null) Text(sub!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ],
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
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation(color),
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
