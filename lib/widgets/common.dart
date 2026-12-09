import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(BuildContext context, String title, {String? body, String ok = "O'chirish"}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok, style: const TextStyle(color: AppColors.expense, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Pastdan chiquvchi forma uchun umumiy o'ram.
Future<T?> showSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: child,
        ),
      ),
    );

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Gradient? gradient;

  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.onLongPress, this.color, this.gradient});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = BorderRadius.circular(24);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: gradient == null ? (color ?? cs.surface) : null,
          gradient: gradient,
          borderRadius: r,
          border: gradient == null ? Border.all(color: cs.outline.withValues(alpha: 0.72)) : null,
          boxShadow: gradient == null
              ? [BoxShadow(color: Colors.black.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.10 : 0.035), blurRadius: 18, offset: const Offset(0, 6))]
              : [BoxShadow(color: gradient.colors.last.withValues(alpha: 0.20), blurRadius: 22, offset: const Offset(0, 8))],
        ),
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class Bubble extends StatelessWidget {
  final String? emoji;
  final IconData? icon;
  final Color color;
  final double size;
  const Bubble({super.key, this.emoji, this.icon, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(size * 0.36)),
        child: emoji != null
            ? Text(emoji!, style: TextStyle(fontSize: size * 0.46))
            : Icon(icon, color: color, size: size * 0.5),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.text, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 26, 4, 12),
        child: Row(
          children: [
            Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2))),
            if (action != null)
              GestureDetector(
                onTap: onAction,
                child: Text(action!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
      );
}

class EmptyState extends StatelessWidget {
  final String emoji;
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.emoji, required this.title, this.subtitle, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 52)),
          Gap.m,
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (subtitle != null) ...[
            Gap.xs,
            Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(color: muted, height: 1.4)),
          ],
          if (action != null) ...[
            Gap.l,
            FilledButton.icon(onPressed: onAction, icon: const Icon(Icons.add_rounded), label: Text(action!)),
          ],
        ],
      ),
    );
  }
}

class Bar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const Bar({super.key, required this.value, required this.color, this.height = 8});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1).toDouble(),
          minHeight: height,
          color: color,
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      );
}

/// "1250000" yozilganda "1 250 000" ko'rinishida guruhlaydi.
class ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var t = newValue.text.replaceAll(RegExp(r'[^\d,.]'), '').replaceAll('.', ',');
    final parts = t.split(',');
    var whole = parts.first;
    if (whole.length > 1) whole = whole.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final b = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) b.write(' ');
      b.write(whole[i]);
    }
    var out = b.toString();
    if (parts.length > 1) out += ',${parts[1].length > 2 ? parts[1].substring(0, 2) : parts[1]}';
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: out.length));
  }
}

class AmountField extends StatelessWidget {
  final TextEditingController controller;
  final String currency;
  final bool autofocus;
  final String hint;
  const AmountField({super.key, required this.controller, required this.currency, this.autofocus = false, this.hint = '0'});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsFormatter()],
        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.5),
        decoration: InputDecoration(hintText: hint, suffixText: currencySymbol(currency)),
      );
}

String fmtInput(double v) {
  final s = fmtNum(v, decimals: 2).replaceAll(' ', ' ');
  return s;
}

class TxnTile extends StatelessWidget {
  final Txn t;
  final VoidCallback? onTap;
  const TxnTile(this.t, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = store.categoryOf(t.categoryId);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final sourceIcon = switch (t.source) {
      'voice' => ' · 🎙',
      'photo' => ' · 🧾',
      'stock' => ' · 📦',
      _ => '',
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Bubble(emoji: c.emoji, color: Color(c.color)),
            Gap.s,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.note.isEmpty ? c.name : t.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text('${c.name} · ${fmtTime(t.dateTime)}$sourceIcon', style: TextStyle(color: muted, fontSize: 13)),
                ],
              ),
            ),
            Text(
              fmtMoney(t.isIncome ? t.amount : -t.amount, t.currency, sign: true),
              style: TextStyle(fontWeight: FontWeight.w700, color: t.isIncome ? AppColors.income : null),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kun bo'yicha guruhlangan ro'yxat.
List<Widget> groupByDay<T>(List<T> items, DateTime Function(T) dateOf, Widget Function(T) build, {Widget Function(DateTime, List<T>)? header}) {
  final out = <Widget>[];
  DateTime? cur;
  var bucket = <T>[];
  void flush() {
    if (cur == null) return;
    final d = cur!;
    out.add(header?.call(d, bucket) ??
        Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 4), child: Text(fmtDayLabel(d), style: const TextStyle(fontWeight: FontWeight.w700))));
    out.addAll(bucket.map(build));
  }

  for (final it in items) {
    final d = dateOf(it);
    if (cur == null || !sameDay(cur!, d)) {
      flush();
      cur = d;
      bucket = [];
    }
    bucket.add(it);
  }
  flush();
  return out;
}

class SegmentTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const SegmentTabs({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: i == index ? cs.primary : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                  child: Text(labels[i],
                      style: TextStyle(fontWeight: FontWeight.w700, color: i == index ? cs.onPrimary : cs.onSurfaceVariant)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<DateTime?> pickDateTime(BuildContext context, DateTime initial, {bool withTime = true}) async {
  final d = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2015),
    lastDate: DateTime(2100),
  );
  if (d == null) return null;
  if (!withTime || !context.mounted) return DateTime(d.year, d.month, d.day, initial.hour, initial.minute);
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
  return DateTime(d.year, d.month, d.day, t?.hour ?? initial.hour, t?.minute ?? initial.minute);
}

class PickTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;
  const PickTile({super.key, required this.icon, required this.label, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            Icon(icon, size: 20, color: cs.onSurfaceVariant),
            Gap.s,
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
            trailing ?? Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}
