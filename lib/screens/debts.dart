import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'forms.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  int _tab = 0; // 0 menga qarzdor, 1 men qarzdorman, 2 yopilgan

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cur = store.currency;
    final all = store.debts;
    final list = switch (_tab) {
      0 => all.where((d) => d.direction == DebtDirection.gave && !d.closed).toList(),
      1 => all.where((d) => d.direction == DebtDirection.took && !d.closed).toList(),
      _ => all.where((d) => d.closed).toList(),
    };
    // Shaxs bo'yicha jamlash
    final byPerson = <String, double>{};
    for (final d in list.where((d) => !d.closed)) {
      byPerson[d.person] = (byPerson[d.person] ?? 0) + store.toMain(d.left, d.currency);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Qarzlar')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        onPressed: () => openDebtForm(context, took: _tab == 1),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Qarz', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
        children: [
          Row(children: [
            Expanded(child: _Total(label: 'Sizga qarzdor', value: fmtMoney(store.owedToMe, cur), color: AppColors.income)),
            Gap.s,
            Expanded(child: _Total(label: 'Siz qarzdorsiz', value: fmtMoney(store.iOwe, cur), color: AppColors.expense)),
          ]),
          Gap.m,
          SegmentTabs(labels: const ['Menga', 'Mendan', 'Yopilgan'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
          if (byPerson.length > 1) ...[
            Gap.m,
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in byPerson.entries) Chip(label: Text('${e.key}: ${fmtCompact(e.value)}')),
            ]),
          ],
          Gap.s,
          if (list.isEmpty)
            EmptyState(
              emoji: '🤝',
              title: _tab == 2 ? "Yopilgan qarz yo'q" : "Qarz yo'q",
              subtitle: _tab == 2 ? null : '«Akmalga 500 ming berdim» deb ayting yoki qo\'lda qo\'shing',
            ),
          for (final d in list)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _DebtCard(d),
            ),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Total({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => AppCard(
        color: color.withValues(alpha: 0.10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18))),
        ]),
      );
}

class _DebtCard extends StatelessWidget {
  final Debt d;
  const _DebtCard(this.d);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final gave = d.direction == DebtDirection.gave;
    final color = gave ? AppColors.income : AppColors.expense;
    final due = d.dueDate == null ? null : DateTime.fromMillisecondsSinceEpoch(d.dueDate!);
    final isLate = due != null && !d.closed && due.isBefore(DateTime.now());
    return AppCard(
      onTap: () => openDebtForm(context, debt: d),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Text(d.person.isEmpty ? '?' : d.person[0].toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18)),
          ),
          Gap.s,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.person, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(
                [
                  fmtDate(DateTime.fromMillisecondsSinceEpoch(d.date)),
                  if (due != null) 'muddat ${fmtDate(due)}',
                  if (d.note.isNotEmpty) d.note,
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: isLate ? AppColors.expense : cs.onSurfaceVariant, fontSize: 13),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmtMoney(d.left, d.currency), style: TextStyle(fontWeight: FontWeight.w800, color: d.closed ? cs.onSurfaceVariant : color)),
            if (d.paid > 0) Text('/ ${fmtMoney(d.amount, d.currency)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          ]),
        ]),
        if (d.paid > 0 && !d.closed) ...[
          Gap.s,
          Bar(value: d.paid / d.amount, color: color, height: 6),
        ],
        if (!d.closed) ...[
          Gap.s,
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
                onPressed: () => openRepay(context, d),
                child: Text(gave ? 'Qaytardi' : 'Qaytardim'),
              ),
            ),
            Gap.s,
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
                onPressed: () async {
                  if (await confirm(context, "To'liq yopilsinmi?", ok: 'Yopish')) {
                    if (context.mounted) await context.read<Store>().repayDebt(d, d.left);
                  }
                },
                child: const Text('Yopish'),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}
