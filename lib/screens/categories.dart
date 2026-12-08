import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'forms.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final type = _tab == 0 ? TxnType.expense : TxnType.income;
    final cats = store.categoriesOf(type);
    final spent = store.spentByCategory(DateTime.now(), type: type);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Toifalar va byudjet')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        onPressed: () => openCategoryForm(context, type: type),
        child: const Icon(Icons.add_rounded),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
        children: [
          SegmentTabs(labels: const ['Xarajat', 'Daromad'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
          Gap.m,
          if (type == TxnType.expense)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text("Toifaga oylik limit qo'ying — oshib ketsa, bosh sahifada qizil bilan ko'rsatamiz.",
                  style: TextStyle(color: muted, height: 1.4)),
            ),
          for (final c in cats)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                onTap: () => openCategoryForm(context, category: c),
                child: Column(children: [
                  Row(children: [
                    Bubble(emoji: c.emoji, color: Color(c.color)),
                    Gap.s,
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          c.monthlyLimit > 0
                              ? 'Shu oy: ${fmtMoney(spent[c.id] ?? 0, store.currency)} / ${fmtMoney(c.monthlyLimit, store.currency)}'
                              : 'Shu oy: ${fmtMoney(spent[c.id] ?? 0, store.currency)}',
                          style: TextStyle(color: muted, fontSize: 13),
                        ),
                      ]),
                    ),
                    Icon(Icons.edit_outlined, color: muted, size: 20),
                  ]),
                  if (c.monthlyLimit > 0) ...[
                    Gap.s,
                    Bar(
                      value: (spent[c.id] ?? 0) / c.monthlyLimit,
                      color: (spent[c.id] ?? 0) > c.monthlyLimit ? AppColors.expense : Color(c.color),
                    ),
                  ],
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
