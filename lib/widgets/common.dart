import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import 'glass.dart';

export 'glass.dart';

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(CupertinoPageRoute(builder: (_) => page));

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(BuildContext context, String title, {String? body, String ok = "O'chirish"}) async {
  final r = await showCupertinoDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (c) => CupertinoTheme(
      data: CupertinoThemeData(brightness: Theme.of(context).brightness),
      child: CupertinoAlertDialog(
        title: Text(title),
        content: body == null ? null : Padding(padding: const EdgeInsets.only(top: 4), child: Text(body)),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    ),
  );
  return r ?? false;
}

/// Sheet yopilgach ham uning yopilish animatsiyasi va klaviatura yopilishi bir necha
/// kadr davom etadi; shu paytda TextField controller'ni hali ishlatadi. Shuning uchun
/// funksiya ichida yaratilgan controller'larni darhol emas, animatsiyadan keyin yo'q qilamiz.
void disposeLater(ChangeNotifier c) => Future.delayed(const Duration(seconds: 1), c.dispose);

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
    final r = BorderRadius.circular(22);
    final content = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: r,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: padding, child: child),
      ),
    );
    if (gradient != null) {
      return DecoratedBox(decoration: BoxDecoration(gradient: gradient, borderRadius: r), child: content);
    }
    if (color != null) {
      return Glass(radius: r, child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: r), child: content));
    }
    return Glass(radius: r, child: content);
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
        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(size * 0.30)),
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
        padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
            if (action != null)
              GestureDetector(
                onTap: onAction,
                behavior: HitTestBehavior.opaque,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(action!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 15, fontWeight: FontWeight.w500)),
                  Icon(CupertinoIcons.chevron_right, size: 14, color: Theme.of(context).colorScheme.primary),
                ]),
              ),
          ],
        ),
      );
}

class EmptyState extends StatelessWidget {
  final String emoji;
  final IconData? icon;
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.emoji, this.icon, required this.title, this.subtitle, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurfaceVariant;
    final glyph = icon ?? _emptyIcons[emoji] ?? CupertinoIcons.sparkles;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          Glass(
            radius: BorderRadius.circular(40),
            tint: cs.primary,
            child: SizedBox(width: 80, height: 80, child: Icon(glyph, size: 38, color: Colors.white)),
          ),
          Gap.m,
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (subtitle != null) ...[
            Gap.xs,
            Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(color: muted, height: 1.4)),
          ],
          if (action != null) ...[
            Gap.l,
            FilledButton.icon(onPressed: onAction, icon: const Icon(CupertinoIcons.add), label: Text(action!)),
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
      'transfer' => ' · 🔁',
      _ => '',
    };
    final acc = store.activeAccounts.length > 1 ? ' · ${store.accountOf(t.accountId).name}' : '';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        child: Row(
          children: [
            CategoryIcon(c),
            Gap.s,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.note.isEmpty ? c.name : t.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16, letterSpacing: -0.3)),
                  const SizedBox(height: 2),
                  Text('${c.name} · ${fmtTime(t.dateTime)}$acc$sourceIcon', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 13)),
                ],
              ),
            ),
            Text(
              fmtMoney(t.isIncome ? t.amount : -t.amount, t.currency, sign: true),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.2, color: t.isIncome ? AppColors.income : null),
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
    final d = cur;
    out.add(header?.call(d, bucket) ??
        Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 4), child: Text(fmtDayLabel(d).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Color(0xFF8E8E93), letterSpacing: 0.1))));
    out.addAll(bucket.map(build));
  }

  for (final it in items) {
    final d = dateOf(it);
    if (cur == null || !sameDay(cur, d)) {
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final thumb = dark ? const Color(0xFF636366) : Colors.white;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
          color: dark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  if (i != index) HapticFeedback.selectionClick();
                  onChanged(i);
                },
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? thumb : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: i == index && !dark
                        ? [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 6, offset: const Offset(0, 2))]
                        : null,
                  ),
                  child: Text(labels[i],
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                          color: i == index ? cs.onSurface : cs.onSurface.withValues(alpha: 0.75))),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// iOS uslubidagi g'ildirakli sana/vaqt tanlagich (pastdan chiqadi).
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial, {bool withTime = true}) async {
  var value = initial;
  final cs = Theme.of(context).colorScheme;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: false,
    backgroundColor: cs.surface,
    builder: (c) => SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
          child: Row(children: [
            CupertinoButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor qilish')),
            const Spacer(),
            CupertinoButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Tayyor', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
        SizedBox(
          height: 230,
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: Theme.of(context).brightness,
              textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: TextStyle(fontSize: 21, color: cs.onSurface)),
            ),
            child: CupertinoDatePicker(
              initialDateTime: initial,
              minimumDate: DateTime(2015),
              maximumDate: DateTime(2100, 12, 31),
              use24hFormat: true,
              mode: withTime ? CupertinoDatePickerMode.dateAndTime : CupertinoDatePickerMode.date,
              onDateTimeChanged: (d) => value = d,
            ),
          ),
        ),
        Gap.s,
      ]),
    ),
  );
  if (ok != true) return null;
  return withTime ? value : DateTime(value.year, value.month, value.day, initial.hour, initial.minute);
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            Icon(icon, size: 20, color: cs.primary),
            Gap.s,
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500))),
            trailing ?? Icon(CupertinoIcons.chevron_right, size: 16, color: cs.onSurfaceVariant.withValues(alpha: 0.6)),
          ]),
        ),
      ),
    );
  }
}

/// iOS "Sozlamalar" uslubidagi rangli kvadrat ikonka.
class IconTile extends StatelessWidget {
  final IconData? icon;
  final String? emoji;
  final Color color;
  final double size;
  const IconTile({super.key, this.icon, this.emoji, required this.color, this.size = 30});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.24)),
        child: emoji != null
            ? Text(emoji!, style: TextStyle(fontSize: size * 0.55))
            : Icon(icon, color: Colors.white, size: size * 0.6),
      );
}

/// iOS "inset grouped" ro'yxati: oq kartochka, ichida ingichka ajratgichlar.
class GroupedSection extends StatelessWidget {
  final String? header;
  final String? footer;
  final List<Widget> children;
  final double dividerIndent;
  const GroupedSection({super.key, this.header, this.footer, required this.children, this.dividerIndent = 58});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = TextStyle(color: cs.onSurfaceVariant, fontSize: 13, letterSpacing: -0.1);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (header != null) Padding(padding: const EdgeInsets.fromLTRB(16, 22, 16, 7), child: Text(header!.toUpperCase(), style: muted)),
      Glass(
        radius: BorderRadius.circular(20),
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i != children.length - 1) Divider(indent: dividerIndent, height: 0.5),
            ],
          ]),
        ),
      ),
      if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(16, 7, 16, 0), child: Text(footer!, style: muted)),
    ]);
  }
}

/// Guruhdagi bitta qator (ikonka · sarlavha · izoh · o'q).
class GroupedTile extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;
  const GroupedTile({super.key, this.leading, required this.title, this.subtitle, this.value, this.trailing, this.onTap, this.titleColor});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: TextStyle(fontSize: 17, letterSpacing: -0.4, color: titleColor ?? cs.onSurface)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                  ),
              ]),
            ),
            if (value != null) Padding(padding: const EdgeInsets.only(left: 8), child: Text(value!, style: TextStyle(fontSize: 17, color: cs.onSurfaceVariant))),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(CupertinoIcons.chevron_right, size: 16, color: cs.onSurfaceVariant.withValues(alpha: 0.55)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// iOS "action sheet" orqali variant tanlash.
Future<T?> pickOption<T>(BuildContext context, String title, List<(T, String)> options, T current) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (c) => CupertinoTheme(
      data: CupertinoThemeData(brightness: Theme.of(context).brightness),
      child: CupertinoActionSheet(
        title: Text(title),
        actions: [
          for (final o in options)
            CupertinoActionSheetAction(
              isDefaultAction: o.$1 == current,
              onPressed: () => Navigator.pop(c, o.$1),
              child: Text(o.$2),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: const Text('Bekor qilish')),
      ),
    ),
  );
}

const Map<String, IconData> _emptyIcons = {
  '🤝': CupertinoIcons.person_2_fill,
  '🗂️': CupertinoIcons.tray_fill,
  '🎯': CupertinoIcons.scope,
  '✨': CupertinoIcons.wand_stars,
  '📦': CupertinoIcons.cube_box_fill,
  '✅': CupertinoIcons.checkmark_seal_fill,
  '🔥': CupertinoIcons.flame_fill,
  '📅': CupertinoIcons.calendar,
};
