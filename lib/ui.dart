import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

// ───────────────────────── Shared theme / helpers ─────────────────────────
class C {
  static const bg = Color(0xFF080D19);
  static const card = Color(0xFF101B30);
  static const card2 = Color(0xFF172640);
  static const gold = Color(0xFFFFD166);
  static const green = Color(0xFF3DDC97);
  static const red = Color(0xFFFF6B6B);
  static const orange = Color(0xFFFFA45C);
  static const blue = Color(0xFF6CB8FF);
  static const muted = Color(0xFF8B98B5);
  static const line = Color(0x1AFFFFFF);
}

Color a(Color c, double o) => c.withValues(alpha: o);
String pad(int n) => n.toString().padLeft(2, '0');

/// Myanmar time (UTC+6:30), independent of the phone's time zone.
DateTime mmNow() => DateTime.now().toUtc().add(const Duration(hours: 6, minutes: 30));

/// 'YYYY-MM-DD' of the current Myanmar day.
String mmToday() {
  final n = mmNow();
  return '${n.year}-${pad(n.month)}-${pad(n.day)}';
}

String fmtKey(String k) {
  if (RegExp(r'^\d{3,4}$').hasMatch(k)) {
    return '${k.substring(0, k.length - 2)}:${k.substring(k.length - 2)}';
  }
  return k;
}

/// 1234567 -> 1,234,567
String money(num n) {
  final s = n.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

const monthsMm = [
  'ဇန်နဝါရီ',
  'ဖေဖော်ဝါရီ',
  'မတ်',
  'ဧပြီ',
  'မေ',
  'ဇွန်',
  'ဇူလိုင်',
  'သြဂုတ်',
  'စက်တင်ဘာ',
  'အောက်တိုဘာ',
  'နိုဝင်ဘာ',
  'ဒီဇင်ဘာ',
];

/// '2026-12-01' -> DateTime.utc(2026,12,1) (null if invalid)
DateTime? parseYmd(String? s) {
  if (s == null) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(s);
  if (m == null) return null;
  return DateTime.utc(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

String prettyDate(String? s) {
  final d = parseYmd(s);
  if (d == null) return s ?? '--';
  return '${d.day} ${monthsMm[d.month - 1]} ${d.year}';
}

// ───────────────────────── Shared widgets ─────────────────────────
class Reveal extends StatelessWidget {
  final Widget child;
  final Duration duration;
  const Reveal({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: child,
        builder: (context, value, content) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - value)),
            child: content,
          ),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: a(color, .14), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          if (trailing != null) Text(trailing!, style: const TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState(this.text, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(children: [
          Icon(icon, size: 44, color: C.muted),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
        ]),
      );
}

/// Rounded dark card used across the new pages.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? border;
  final VoidCallback? onTap;
  final EdgeInsets margin;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color,
    this.border,
    this.onTap,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        decoration: BoxDecoration(
          color: color ?? C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border ?? C.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

/// Pill-style segmented switcher.
class Seg extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const Seg({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: C.line),
        ),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? a(C.gold, .18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: i == index ? C.gold : C.muted,
                      )),
                ),
              ),
            ),
        ]),
      );
}

/// Inline error / offline notice with a retry button.
class NoticeBar extends StatelessWidget {
  final String text;
  final VoidCallback? onRetry;
  final bool offline;
  const NoticeBar(this.text, {super.key, this.onRetry, this.offline = false});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        decoration: BoxDecoration(
          color: a(offline ? C.orange : C.red, .12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: a(offline ? C.orange : C.red, .35)),
        ),
        child: Row(children: [
          Icon(offline ? Icons.cloud_off_rounded : Icons.error_outline_rounded,
              color: offline ? C.orange : C.red, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
          if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('ထပ်စမ်း')),
        ]),
      );
}

class SkeletonBox extends StatelessWidget {
  final double height;
  const SkeletonBox({super.key, this.height = 90});
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: a(C.card, .7), borderRadius: BorderRadius.circular(20)),
      );
}

void showBottomPanel(BuildContext context, Widget child) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.card2,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .85),
        child: child,
      ),
    ),
  );
}

void copyText(BuildContext context, String text, {String? msg}) {
  Clipboard.setData(ClipboardData(text: text));
  HapticFeedback.selectionClick();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg ?? '$text ကို ကူးယူပြီးပါပြီ'),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(milliseconds: 1400),
    ));
}
