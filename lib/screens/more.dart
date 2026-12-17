import 'package:flutter/cupertino.dart';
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
    Widget tile(IconData icon, Color color, String title, String sub, VoidCallback onTap) =>
        GroupedTile(leading: IconTile(icon: icon, color: color), title: title, subtitle: sub, onTap: onTap);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text("Barcha bo'limlar", style: Theme.of(context).textTheme.headlineLarge),
          ),
          GroupedSection(header: 'Moliya', children: [
            tile(CupertinoIcons.creditcard_fill, AppColors.task, "Hisoblar va o'tkazmalar",
                store.hideBalance ? '${store.activeAccounts.length} ta hisob' : 'Jami ${fmtCompact(store.totalBalance)} · ${store.activeAccounts.length} ta hisob',
                () => push(context, const AccountsScreen())),
            tile(CupertinoIcons.person_2_fill, AppColors.debt, 'Qarzlar',
                'Sizga ${fmtCompact(store.owedToMe)} · Sizdan ${fmtCompact(store.iOwe)}', () => push(context, const DebtsScreen())),
            tile(CupertinoIcons.scope, AppColors.goal, 'Maqsadlar', "${store.goals.length} ta jamg'arma maqsadi",
                () => push(context, const GoalsScreen())),
            tile(CupertinoIcons.chart_bar_alt_fill, AppColors.income, 'Hisobot', 'Xarajat va daromad tahlili', () => Shell.goTo(context, 1)),
            tile(CupertinoIcons.tag_fill, AppColors.expense, 'Toifalar va byudjet', 'Oylik limitlar',
                () => push(context, const CategoriesScreen())),
          ]),
          GroupedSection(header: 'Biznes', children: [
            tile(CupertinoIcons.cube_box_fill, AppColors.stock, 'Ombor', low > 0 ? '$low ta mahsulot tugayapti' : '${store.products.length} ta mahsulot',
                () => push(context, const InventoryScreen())),
          ]),
          GroupedSection(header: 'Rejalar', children: [
            tile(CupertinoIcons.calendar, AppColors.expense, 'Taqvim', "Tadbirlar, uchrashuvlar, tug'ilgan kunlar",
                () => push(context, const PlansScreen(initialTab: 1, standalone: true))),
            tile(CupertinoIcons.checkmark_square_fill, AppColors.accent, 'Vazifalar', '$openTasks ta ochiq vazifa',
                () => push(context, const PlansScreen(standalone: true))),
            tile(CupertinoIcons.flame_fill, AppColors.habit, 'Odatlar', '${store.habits.length} ta odat',
                () => push(context, const PlansScreen(initialTab: 2, standalone: true))),
          ]),
          GroupedSection(header: ' ', children: [
            tile(CupertinoIcons.gear_alt_fill, const Color(0xFF8E8E93), 'Sozlamalar', 'Valyuta ($cur), mavzu, sinxron, zaxira',
                () => push(context, const SettingsScreen())),
          ]),
        ],
      ),
    );
  }
}
