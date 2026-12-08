import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'forms.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final goals = store.goals;
    return Scaffold(
      appBar: AppBar(title: const Text('Maqsadlar')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        onPressed: () => openGoalForm(context),
        child: const Icon(Icons.add_rounded),
      ),
      body: goals.isEmpty
          ? EmptyState(
              emoji: '🎯',
              title: "Jamg'arma maqsadi qo'ying",
              subtitle: "Uy, mashina, to'y — qancha qolganini va oyiga qancha yig'ish kerakligini ko'rsatamiz",
              action: "Maqsad qo'shish",
              onAction: () => openGoalForm(context),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
              children: [
                for (final g in goals)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () => openGoalForm(context, goal: g),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Bubble(emoji: g.emoji, color: AppColors.goal, size: 48),
                          Gap.s,
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(g.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                              Text('${fmtMoney(g.saved, store.currency)} / ${fmtMoney(g.target, store.currency)}',
                                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                            ]),
                          ),
                          Text('${(g.progress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.goal)),
                        ]),
                        Gap.s,
                        Bar(value: g.progress, color: AppColors.goal, height: 10),
                        if (g.deadline != null && g.progress < 1) ...[
                          Gap.s,
                          Builder(builder: (_) {
                            final end = DateTime.fromMillisecondsSinceEpoch(g.deadline!);
                            final now = DateTime.now();
                            final months = ((end.year - now.year) * 12 + end.month - now.month).clamp(1, 1200);
                            final perMonth = (g.target - g.saved) / months;
                            return Text(
                              '${fmtDate(end, withYear: true)} gacha · oyiga ~${fmtMoney(perMonth, store.currency)}',
                              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                            );
                          }),
                        ],
                        if (g.progress >= 1) ...[
                          Gap.s,
                          const Text('🎉 Maqsadga erishildi!', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.income)),
                        ],
                        Gap.s,
                        Row(children: [
                          Expanded(
                            child: FilledButton.tonal(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(42)),
                              onPressed: () => openGoalDeposit(context, g),
                              child: const Text("+ Qo'shish"),
                            ),
                          ),
                          Gap.s,
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(42)),
                              onPressed: g.saved > 0 ? () => openGoalDeposit(context, g, withdraw: true) : null,
                              child: const Text('− Olish'),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
