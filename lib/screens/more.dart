import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'accounts.dart';
import 'categories.dart';
import 'debts.dart';
import 'goals.dart';
import 'inventory.dart';
import 'plans.dart';
import 'settings.dart';
import 'shell.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cur = store.currency;
    final openTasks = store.tasks.where((t) => !t.done).length;
    final low = store.products.where((p) => p.low).length;
    final items = <(String, String, String, Color, VoidCallback)>[
      ('💳', "Hisoblar va o'tkazmalar", store.hideBalance ? '${store.activeAccounts.length} ta hisob' : 'Jami ${fmtCompact(store.totalBalance)} · ${store.activeAccounts.length} ta hisob',
          AppColors.task, () => push(context, const AccountsScreen())),
      ('🤝', 'Qarzlar', 'Sizga ${fmtCompact(store.owedToMe)} · Sizdan ${fmtCompact(store.iOwe)}', AppColors.debt,
          () => push(context, const DebtsScreen())),
      ('📦', 'Ombor', low > 0 ? '$low ta mahsulot tugayapti' : '${store.products.length} ta mahsulot', AppColors.stock,
          () => push(context, const InventoryScreen())),
      ('🎯', 'Maqsadlar', "${store.goals.length} ta jamg'arma maqsadi", AppColors.goal, () => push(context, const GoalsScreen())),
      ('📅', 'Taqvim', "Tadbirlar, uchrashuvlar, tug'ilgan kunlar", AppColors.task,
          () => push(context, const PlansScreen(initialTab: 1, standalone: true))),
      ('✅', 'Vazifalar', '$openTasks ta ochiq vazifa', AppColors.task, () => push(context, const PlansScreen(standalone: true))),
      ('🔥', 'Odatlar', '${store.habits.length} ta odat', AppColors.habit,
          () => push(context, const PlansScreen(initialTab: 2, standalone: true))),
      ('📊', 'Hisobot', 'Xarajat va daromad tahlili', AppColors.income, () => Shell.goTo(context, 1)),
      ('🏷️', 'Toifalar va byudjet', 'Oylik limitlar', AppColors.expense, () => push(context, const CategoriesScreen())),
      ('⚙️', 'Sozlamalar', 'Valyuta ($cur), mavzu, sinxron, zaxira', Theme.of(context).colorScheme.onSurfaceVariant,
          () => push(context, const SettingsScreen())),
    ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          Text("Barcha bo'limlar", style: Theme.of(context).textTheme.headlineMedium),
          Text('Hammasi bir joyda', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          Gap.m,
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: it.$5,
                child: Row(children: [
                  Bubble(emoji: it.$1, color: it.$4, size: 50),
                  Gap.m,
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(it.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(it.$3, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
