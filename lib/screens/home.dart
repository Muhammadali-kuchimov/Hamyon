import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'add_sheet.dart';
import 'debts.dart';
import 'forms.dart';
import 'inventory.dart';
import 'settings.dart';
import 'shell.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final month = store.txnsOfMonth(now);
    final income = store.sumOf(month, TxnType.income);
    final expense = store.sumOf(month, TxnType.expense);
    final cur = store.currency;

    final todayTasks = store.tasks
        .where((t) => !t.done && t.due != null && (sameDay(t.due!, now) || t.overdue))
        .take(4)
        .toList();
    final todayEvents = store.events.where((e) => e.occursOn(now)).toList();
    final budgets = store.categoriesOf(TxnType.expense).where((c) => c.monthlyLimit > 0).toList();
    final spent = store.spentByCategory(now);
    final lowStock = store.products.where((p) => p.low).toList();
    final recent = store.txns.take(6).toList();

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          // ── Sarlavha
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${greeting()}${store.name.isEmpty ? '' : ', ${store.name}'}!',
                    style: Theme.of(context).textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${weekdaysUz[now.weekday - 1]}, ${fmtDate(now)}', style: TextStyle(color: cs.onSurfaceVariant)),
              ]),
            ),
            if (store.serverUrl.isNotEmpty)
              IconButton(
                tooltip: 'Sinxronlash',
                onPressed: store.syncing ? null : () => store.syncNow(),
                icon: store.syncing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(store.syncError == null ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                        color: store.syncError == null ? cs.onSurfaceVariant : AppColors.expense),
              ),
            IconButton(onPressed: () => push(context, const SettingsScreen()), icon: const Icon(Icons.settings_outlined)),
          ]),
          Gap.m,

          // ── Balans kartasi
          _BalanceCard(income: income, expense: expense, currency: cur, hidden: store.hideBalance, month: now),
          Gap.s,

          // ── AI tez qo'shish
          AppCard(
            onTap: () => showAddSheet(context),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              const Bubble(icon: Icons.mic_rounded, color: AppColors.accent, size: 40),
              Gap.s,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text("Gapirib qo'shing", style: TextStyle(fontWeight: FontWeight.w700)),
                  Text('«Tushlik 45 ming» — qolganini o\'zim to\'ldiraman', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                ]),
              ),
              Icon(Icons.auto_awesome_rounded, color: cs.primary),
            ]),
          ),

          // ── Bugun
          if (todayTasks.isNotEmpty || todayEvents.isNotEmpty || store.habits.isNotEmpty) ...[
            SectionTitle('Bugun', action: 'Rejalar', onAction: () => Shell.goTo(context, 2)),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(children: [
                for (final e in todayEvents)
                  ListTile(
                    dense: true,
                    leading: Text(e.type == EventKind.birthday ? '🎂' : '📅', style: const TextStyle(fontSize: 22)),
                    title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: e.type == EventKind.birthday ? const Text("Tug'ilgan kun") : Text(fmtTime(e.dateTime)),
                  ),
                for (final t in todayTasks)
                  CheckboxListTile(
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: t.done,
                    onChanged: (v) {
                      t.done = v ?? false;
                      store.save(t);
                    },
                    title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(fmtDue(t.due!), style: TextStyle(color: t.overdue ? AppColors.expense : null)),
                  ),
                if (store.habits.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final h in store.habits)
                        FilterChip(
                          label: Text('${h.emoji} ${h.title}'),
                          selected: h.isDone(now),
                          onSelected: (_) => store.toggleHabit(h, now),
                        ),
                    ]),
                  ),
              ]),
            ),
          ],

          // ── Qarzlar
          if (store.owedToMe > 0 || store.iOwe > 0) ...[
            const SectionTitle('Qarzlar'),
            AppCard(
              onTap: () => push(context, const DebtsScreen()),
              child: Row(children: [
                Expanded(child: _Stat(label: 'Sizga qarzdor', value: fmtMoney(store.owedToMe, cur), color: AppColors.income)),
                Container(width: 1, height: 36, color: cs.outline),
                Gap.m,
                Expanded(child: _Stat(label: 'Siz qarzdorsiz', value: fmtMoney(store.iOwe, cur), color: AppColors.expense)),
              ]),
            ),
          ],

          // ── Byudjet
          if (budgets.isNotEmpty) ...[
            const SectionTitle('Oylik byudjet'),
            AppCard(
              child: Column(children: [
                for (final c in budgets) ...[
                  Row(children: [
                    Text(c.emoji),
                    Gap.xs,
                    Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text('${fmtCompact(spent[c.id] ?? 0)} / ${fmtCompact(c.monthlyLimit)}',
                        style: TextStyle(color: (spent[c.id] ?? 0) > c.monthlyLimit ? AppColors.expense : cs.onSurfaceVariant, fontSize: 13)),
                  ]),
                  Gap.xs,
                  Bar(
                    value: (spent[c.id] ?? 0) / c.monthlyLimit,
                    color: (spent[c.id] ?? 0) > c.monthlyLimit
                        ? AppColors.expense
                        : ((spent[c.id] ?? 0) > c.monthlyLimit * 0.8 ? AppColors.debt : Color(c.color)),
                  ),
                  if (c != budgets.last) Gap.m,
                ],
              ]),
            ),
          ],

          // ── Ombor ogohlantirishi
          if (lowStock.isNotEmpty) ...[
            Gap.m,
            AppCard(
              onTap: () => push(context, const InventoryScreen()),
              color: AppColors.stock.withValues(alpha: 0.10),
              child: Row(children: [
                const Text('📦', style: TextStyle(fontSize: 24)),
                Gap.s,
                Expanded(
                  child: Text('${lowStock.length} ta mahsulot tugayapti: ${lowStock.take(3).map((p) => p.name).join(', ')}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                const Icon(Icons.chevron_right_rounded),
              ]),
            ),
          ],

          // ── Oxirgi yozuvlar
          SectionTitle("Oxirgi yozuvlar", action: recent.isEmpty ? null : 'Hammasi', onAction: () => Shell.goTo(context, 1)),
          if (recent.isEmpty)
            AppCard(
              child: EmptyState(
                emoji: '✨',
                title: 'Shu yerdan boshlang',
                subtitle: "Birinchi xarajatingizni qo'shing — ovoz, chek surati yoki qo'lda",
                action: "Qo'shish",
                onAction: () => showAddSheet(context),
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [for (final t in recent) TxnTile(t, onTap: () => openTxnForm(context, txn: t))]),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Stat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: color)),
        ),
      ]);
}

class _BalanceCard extends StatelessWidget {
  final double income;
  final double expense;
  final String currency;
  final bool hidden;
  final DateTime month;
  const _BalanceCard({required this.income, required this.expense, required this.currency, required this.hidden, required this.month});

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final bal = income - expense;
    String show(double v) => hidden ? '••••••' : fmtMoney(v, currency);
    const ink = AppColors.onAccent;
    return AppCard(
      padding: const EdgeInsets.all(20),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFD9FB6B), Color(0xFFA8E03A)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: ink.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(20)),
            child: Text('${monthsUz[month.month - 1]} balansi', style: const TextStyle(color: ink, fontWeight: FontWeight.w700)),
          ),
          const Spacer(),
          IconButton(
            onPressed: () => store.hideBalance = !hidden,
            icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: ink),
          ),
        ]),
        Gap.xs,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(show(bal), style: const TextStyle(color: ink, fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: -1.2)),
        ),
        Gap.m,
        Row(children: [
          Expanded(child: _mini(Icons.south_west_rounded, 'Daromad', show(income))),
          Gap.s,
          Expanded(child: _mini(Icons.north_east_rounded, 'Xarajat', show(expense))),
        ]),
        Gap.m,
        Row(children: [
          Expanded(
            child: _btn('Xarajat', Icons.remove_rounded, () => openTxnForm(context)),
          ),
          Gap.s,
          Expanded(
            child: _btn('Daromad', Icons.add_rounded, () => openTxnForm(context, type: TxnType.income)),
          ),
        ]),
      ]),
    );
  }

  Widget _mini(IconData icon, String label, String value) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.onAccent.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.onAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(color: AppColors.onAccent.withValues(alpha: 0.65), fontSize: 12)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: const TextStyle(color: AppColors.onAccent, fontWeight: FontWeight.w800)),
              ),
            ]),
          ),
        ]),
      );

  Widget _btn(String label, IconData icon, VoidCallback onTap) => Material(
        color: AppColors.onAccent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: AppColors.accent, size: 20),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );
}
