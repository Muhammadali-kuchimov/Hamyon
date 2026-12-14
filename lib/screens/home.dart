import 'package:flutter/cupertino.dart';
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
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${weekdaysUz[now.weekday - 1]}, ${fmtDate(now)}'.toUpperCase(),
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.2)),
                const SizedBox(height: 2),
                Text(store.name.isEmpty ? greeting() : '${greeting()},\n${store.name}',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(height: 1.12), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (store.serverUrl.isNotEmpty)
              IconButton(
                tooltip: 'Sinxronlash',
                onPressed: store.syncing ? null : () => store.syncNow(),
                icon: store.syncing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(store.syncError == null ? CupertinoIcons.cloud : CupertinoIcons.exclamationmark_circle,
                        color: store.syncError == null ? cs.onSurfaceVariant : AppColors.expense),
              ),
            _CircleButton(icon: CupertinoIcons.gear_alt, onTap: () => push(context, const SettingsScreen())),
          ]),
          const SizedBox(height: 20),

          // ── Balans kartasi
          _BalanceCard(income: income, expense: expense, currency: cur, hidden: store.hideBalance, month: now),
          const SizedBox(height: 12),

          // ── AI tez qo'shish
          AppCard(
            onTap: () => showAddSheet(context),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(gradient: AppColors.cardGradient, borderRadius: BorderRadius.circular(12)),
                child: const Icon(CupertinoIcons.waveform, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Ovoz bilan yozing', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, letterSpacing: -0.3)),
                  const SizedBox(height: 1),
                  Text('«Kofe 25 ming» deng — summa va toifa tayyor', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                ]),
              ),
              Icon(CupertinoIcons.sparkles, color: cs.primary, size: 22),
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
                Container(width: 0.5, height: 36, color: cs.outline),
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
                    CategoryIcon(c, size: 26),
                    const SizedBox(width: 10),
                    Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text('${fmtCompact(spent[c.id] ?? 0)} / ${fmtCompact(c.monthlyLimit)}',
                        style: TextStyle(color: (spent[c.id] ?? 0) > c.monthlyLimit ? AppColors.expense : cs.onSurfaceVariant, fontSize: 13)),
                  ]),
                  Gap.xs,
                  Bar(
                    value: (spent[c.id] ?? 0) / c.monthlyLimit,
                    color: (spent[c.id] ?? 0) > c.monthlyLimit
                        ? AppColors.expense
                        : ((spent[c.id] ?? 0) > c.monthlyLimit * 0.8 ? AppColors.debt : Color(c.tone)),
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
                Icon(CupertinoIcons.chevron_right, size: 16, color: cs.onSurfaceVariant),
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Column(children: [
                for (final t in recent) ...[
                  TxnTile(t, onTap: () => openTxnForm(context, txn: t)),
                  if (t != recent.last) const Divider(indent: 58),
                ],
              ]),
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

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _CircleButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 4),
      child: Glass(
        radius: BorderRadius.circular(22),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 22, color: cs.onSurface)),
          ),
        ),
      ),
    );
  }
}

/// Apple Card / Wallet uslubidagi balans kartasi.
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
    const ink = Colors.white;
    final soft = Colors.white.withValues(alpha: 0.72);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: const Color(0xFF2B4FD8).withValues(alpha: 0.30), blurRadius: 28, offset: const Offset(0, 12))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(children: [
          const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: AppColors.cardGradient))),
          // shisha yaltirog'i: yuqori chap burchakdan diagonal nur
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0.0), Colors.white.withValues(alpha: 0.06)],
                  stops: const [0, 0.45, 1],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1),
              ),
            ),
          ),
          // yumshoq yorug'lik dog'i
          Positioned(
            right: -60,
            top: -80,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('${monthsUz[month.month - 1]} balansi', style: TextStyle(color: soft, fontSize: 15, fontWeight: FontWeight.w500)),
                const Spacer(),
                IconButton(
                  onPressed: () => store.hideBalance = !hidden,
                  icon: Icon(hidden ? CupertinoIcons.eye_slash : CupertinoIcons.eye, color: soft, size: 22),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(show(bal),
                      style: const TextStyle(color: ink, fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: -1.4, height: 1.1)),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(children: [
                  Expanded(child: _mini(CupertinoIcons.arrow_down_left, 'Daromad', show(income))),
                  Container(width: 0.5, height: 34, color: Colors.white.withValues(alpha: 0.3)),
                  const SizedBox(width: 14),
                  Expanded(child: _mini(CupertinoIcons.arrow_up_right, 'Xarajat', show(expense))),
                ]),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(children: [
                  Expanded(child: _btn('Xarajat', CupertinoIcons.minus, () => openTxnForm(context))),
                  const SizedBox(width: 10),
                  Expanded(child: _btn('Daromad', CupertinoIcons.plus, () => openTxnForm(context, type: TxnType.income), filled: true)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _mini(IconData icon, String label, String value) => Row(children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle),
          child: Icon(icon, size: 15, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.2)),
            ),
          ]),
        ),
      ]);

  Widget _btn(String label, IconData icon, VoidCallback onTap, {bool filled = false}) => Material(
        color: filled ? Colors.white : Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: filled ? const Color(0xFF2B4FD8) : Colors.white, size: 18),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(color: filled ? const Color(0xFF2B4FD8) : Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
            ]),
          ),
        ),
      );
}
