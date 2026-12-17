import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'accounts.dart';
import 'categories.dart';
import 'forms.dart';

class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key});

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int _filter = 0; // 0 hammasi, 1 xarajat, 2 daromad
  String _query = '';
  String? _category;
  bool _searching = false;

  void _shift(int d) => setState(() {
        _month = DateTime(_month.year, _month.month + d);
        _category = null;
      });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final cur = store.currency;
    final all = store.txnsOfMonth(_month);
    final income = store.sumOf(all, TxnType.income);
    final expense = store.sumOf(all, TxnType.expense);

    var list = all;
    if (_filter == 1) list = list.where((t) => !t.isIncome).toList();
    if (_filter == 2) list = list.where((t) => t.isIncome).toList();
    if (_category != null) list = list.where((t) => t.categoryId == _category).toList();
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list.where((t) => t.note.toLowerCase().contains(q) || store.categoryOf(t.categoryId).name.toLowerCase().contains(q)).toList();
    }

    final chartType = _filter == 2 ? TxnType.income : TxnType.expense;
    final byCat = store.spentByCategory(_month, type: chartType);
    final isThisMonth = _month.year == DateTime.now().year && _month.month == DateTime.now().month;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            sliver: SliverList.list(children: [
              Row(children: [
                Expanded(
                  child: _searching
                      ? TextField(
                          autofocus: true,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: const InputDecoration(hintText: 'Qidirish…', prefixIcon: Icon(CupertinoIcons.search)),
                        )
                      : Text('Moliya', style: Theme.of(context).textTheme.headlineLarge),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    _searching = !_searching;
                    if (!_searching) _query = '';
                  }),
                  icon: Icon(_searching ? CupertinoIcons.xmark : CupertinoIcons.search),
                ),
                IconButton(
                  tooltip: "Hisoblar va o'tkazmalar",
                  onPressed: () => push(context, const AccountsScreen()),
                  icon: const Icon(Icons.account_balance_rounded),
                ),
                IconButton(
                  tooltip: 'Toifalar va byudjet',
                  onPressed: () => push(context, const CategoriesScreen()),
                  icon: const Icon(CupertinoIcons.slider_horizontal_3),
                ),
              ]),
              Gap.s,
              const AccountsStrip(),
              Gap.s,
              Row(children: [
                IconButton.filledTonal(onPressed: () => _shift(-1), icon: const Icon(CupertinoIcons.chevron_left)),
                Expanded(
                  child: Text(
                    '${monthsUz[_month.month - 1]} ${_month.year}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton.filledTonal(onPressed: isThisMonth ? null : () => _shift(1), icon: const Icon(CupertinoIcons.chevron_right)),
              ]),
              Gap.s,
              Row(children: [
                _SumBox(label: 'Daromad', value: income, color: AppColors.income, currency: cur),
                Gap.s,
                _SumBox(label: 'Xarajat', value: expense, color: AppColors.expense, currency: cur),
                Gap.s,
                _SumBox(label: 'Qoldi', value: income - expense, color: cs.onSurface, currency: cur),
              ]),
              Gap.m,
              SegmentTabs(
                labels: const ['Hammasi', 'Xarajat', 'Daromad'],
                index: _filter,
                onChanged: (i) => setState(() {
                  _filter = i;
                  _category = null;
                }),
              ),
              if (byCat.isNotEmpty) ...[
                Gap.m,
                _CategoryChart(
                  byCat: byCat,
                  selected: _category,
                  onSelect: (id) => setState(() => _category = _category == id ? null : id),
                  title: chartType == TxnType.income ? 'Daromad manbalari' : 'Xarajatlar tarkibi',
                ),
                Gap.s,
                _DailyChart(month: _month, txns: all.where((t) => t.type == chartType).toList(), color: chartType == TxnType.income ? AppColors.income : AppColors.expense),
              ],
              if (_category != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: InputChip(
                      avatar: CategoryIcon(store.categoryOf(_category!), size: 22),
                      label: Text(store.categoryOf(_category!).name),
                      onDeleted: () => setState(() => _category = null),
                    ),
                  ),
                ),
            ]),
          ),
          if (list.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyState(emoji: '🗂️', title: "Bu davrda yozuv yo'q", subtitle: "Pastdagi + tugmasi orqali qo'shing"),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 120),
              sliver: SliverList.list(
                children: groupByDay<Txn>(
                  list,
                  (t) => t.dateTime,
                  (t) => TxnTile(t, onTap: () => openTxnForm(context, txn: t)),
                  header: (d, items) {
                    final net = items.fold<double>(0, (s, t) => s + (t.isIncome ? 1 : -1) * store.toMain(t.amount, t.currency));
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
                      child: Row(children: [
                        Expanded(child: Text(fmtDayLabel(d), style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text(fmtMoney(net, cur, sign: true), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                      ]),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SumBox extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final String currency;
  const _SumBox({required this.label, required this.value, required this.color, required this.currency});

  @override
  Widget build(BuildContext context) => Expanded(
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(fmtCompact(value), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: color)),
            ),
            Text(currencySymbol(currency), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
          ]),
        ),
      );
}

class _CategoryChart extends StatelessWidget {
  final Map<String, double> byCat;
  final String? selected;
  final ValueChanged<String> onSelect;
  final String title;
  const _CategoryChart({required this.byCat, required this.selected, required this.onSelect, required this.title});

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final cs = Theme.of(context).colorScheme;
    final entries = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<double>(0, (s, e) => s + e.value);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        Gap.m,
        Row(children: [
          SizedBox(
            width: 140,
            height: 140,
            child: Stack(alignment: Alignment.center, children: [
              PieChart(PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 46,
                sections: [
                  for (final e in entries)
                    PieChartSectionData(
                      value: e.value,
                      color: Color(store.categoryOf(e.key).tone),
                      radius: selected == e.key ? 24 : 18,
                      showTitle: false,
                    ),
                ],
              )),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(fmtCompact(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text('jami', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
              ]),
            ]),
          ),
          Gap.m,
          Expanded(
            child: Column(children: [
              for (final e in entries.take(6))
                InkWell(
                  onTap: () => onSelect(e.key),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: Color(store.categoryOf(e.key).tone), shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(store.categoryOf(e.key).name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: selected == e.key ? FontWeight.w800 : FontWeight.w500, fontSize: 13)),
                      ),
                      Text('${(e.value / total * 100).round()}%', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ]),
    );
  }
}

class _DailyChart extends StatelessWidget {
  final DateTime month;
  final List<Txn> txns;
  final Color color;
  const _DailyChart({required this.month, required this.txns, required this.color});

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final cs = Theme.of(context).colorScheme;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final perDay = List<double>.filled(days, 0);
    for (final t in txns) {
      perDay[t.dateTime.day - 1] += store.toMain(t.amount, t.currency);
    }
    final maxV = perDay.fold<double>(0, (a, b) => math.max(a, b));
    final avg = perDay.fold<double>(0, (s, v) => s + v) / days;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Kunlar kesimida', style: TextStyle(fontWeight: FontWeight.w700))),
          Text("o'rtacha ${fmtCompact(avg)}/kun", style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        ]),
        Gap.m,
        SizedBox(
          height: 120,
          child: BarChart(BarChartData(
            maxY: maxV <= 0 ? 1 : maxV * 1.1,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => cs.surfaceContainerHighest,
                getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                  '${group.x}-kun\n${fmtCompact(rod.toY)}',
                  TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 20,
                  getTitlesWidget: (v, meta) {
                    final d = v.toInt();
                    if (d != 1 && d % 5 != 0) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('$d', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 10)),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < days; i++)
                BarChartGroupData(x: i + 1, barRods: [
                  BarChartRodData(
                    toY: perDay[i],
                    width: 6,
                    color: perDay[i] > avg * 1.8 && avg > 0 ? AppColors.debt : color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ]),
            ],
          )),
        ),
      ]),
    );
  }
}
