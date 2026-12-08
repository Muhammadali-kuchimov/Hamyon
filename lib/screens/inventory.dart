import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';

String _q(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final cur = store.currency;
    final now = DateTime.now();
    var products = store.products;
    if (_query.isNotEmpty) products = products.where((p) => p.name.toLowerCase().contains(_query.toLowerCase())).toList();
    final value = store.products.fold<double>(0, (s, p) => s + p.qty * p.buyPrice);
    final todaySales = store.stockMoves
        .where((m) => m.type != StockKind.inbound && sameDay(DateTime.fromMillisecondsSinceEpoch(m.date), now))
        .fold<double>(0, (s, m) => s + m.total);
    final credit = store.debts.where((d) => !d.closed && d.note.startsWith('Nasiya:')).fold<double>(0, (s, d) => s + d.left);

    return Scaffold(
      appBar: AppBar(title: const Text('Ombor')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        onPressed: () => openProductForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Mahsulot', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
        children: [
          Row(children: [
            _Kpi(label: 'Ombor qiymati', value: fmtCompact(value), color: AppColors.stock),
            Gap.s,
            _Kpi(label: 'Bugungi sotuv', value: fmtCompact(todaySales), color: AppColors.income),
            Gap.s,
            _Kpi(label: 'Nasiyada', value: fmtCompact(credit), color: AppColors.debt),
          ]),
          Gap.m,
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(hintText: 'Mahsulot qidirish', prefixIcon: Icon(Icons.search_rounded)),
          ),
          Gap.s,
          if (products.isEmpty)
            const EmptyState(
              emoji: '📦',
              title: "Omborda mahsulot yo'q",
              subtitle: "Mahsulot qo'shing: kirim, sotuv va nasiya avtomatik moliya va qarzlarga yoziladi",
            ),
          for (final p in products)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AppCard(
                onTap: () => push(context, ProductScreen(productId: p.id)),
                child: Row(children: [
                  Bubble(icon: Icons.inventory_2_outlined, color: p.low ? AppColors.expense : AppColors.stock),
                  Gap.s,
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('Sotuv: ${fmtMoney(p.sellPrice, cur)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${_q(p.qty)} ${p.unit}', style: TextStyle(fontWeight: FontWeight.w800, color: p.low ? AppColors.expense : null)),
                    if (p.low) const Text('tugayapti', style: TextStyle(color: AppColors.expense, fontSize: 12)),
                  ]),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Kpi({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
        child: AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: color))),
          ]),
        ),
      );
}

class ProductScreen extends StatelessWidget {
  final String productId;
  const ProductScreen({super.key, required this.productId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    Product? p;
    for (final x in store.products) {
      if (x.id == productId) p = x;
    }
    if (p == null) return const Scaffold(body: Center(child: Text("Mahsulot o'chirilgan")));
    final product = p;
    final moves = store.stockMoves.where((m) => m.productId == productId).toList();
    final cur = store.currency;

    return Scaffold(
      appBar: AppBar(
        title: Text(product.name),
        actions: [IconButton(onPressed: () => openProductForm(context, product: product), icon: const Icon(Icons.edit_outlined))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
        children: [
          AppCard(
            child: Column(children: [
              Text('${_q(product.qty)} ${product.unit}',
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: product.low ? AppColors.expense : null)),
              Text('qoldiq', style: TextStyle(color: cs.onSurfaceVariant)),
              Gap.m,
              Row(children: [
                Expanded(child: _info(context, 'Olish narxi', fmtMoney(product.buyPrice, cur))),
                Expanded(child: _info(context, 'Sotish narxi', fmtMoney(product.sellPrice, cur))),
                Expanded(child: _info(context, 'Foyda/dona', fmtMoney(product.sellPrice - product.buyPrice, cur))),
              ]),
            ]),
          ),
          Gap.m,
          Row(children: [
            _action(context, 'Kirim', Icons.add_box_outlined, AppColors.task, () => openMoveForm(context, product, StockKind.inbound)),
            Gap.s,
            _action(context, 'Sotuv', Icons.point_of_sale_rounded, AppColors.income, () => openMoveForm(context, product, StockKind.sale)),
            Gap.s,
            _action(context, 'Nasiya', Icons.receipt_long_outlined, AppColors.debt, () => openMoveForm(context, product, StockKind.credit)),
          ]),
          const SectionTitle('Harakatlar tarixi'),
          if (moves.isEmpty) Text("Hali harakat yo'q", style: TextStyle(color: cs.onSurfaceVariant)),
          for (final m in moves)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Bubble(
                icon: switch (m.type) {
                  StockKind.inbound => Icons.south_rounded,
                  StockKind.sale => Icons.north_rounded,
                  StockKind.credit => Icons.schedule_rounded,
                },
                color: switch (m.type) {
                  StockKind.inbound => AppColors.task,
                  StockKind.sale => AppColors.income,
                  StockKind.credit => AppColors.debt,
                },
                size: 40,
              ),
              title: Text(
                '${switch (m.type) { StockKind.inbound => 'Kirim', StockKind.sale => 'Sotuv', StockKind.credit => 'Nasiya' }} · ${_q(m.qty)} ${product.unit}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text([fmtDue(DateTime.fromMillisecondsSinceEpoch(m.date)), if (m.customer.isNotEmpty) m.customer].join(' · ')),
              trailing: Text(fmtMoney(m.total, cur), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }

  Widget _info(BuildContext context, String label, String value) => Column(children: [
        Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
        const SizedBox(height: 2),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700))),
      ]);

  Widget _action(BuildContext context, String label, IconData icon, Color color, VoidCallback onTap) => Expanded(
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            Icon(icon, color: color),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}

Future<void> openProductForm(BuildContext context, {Product? product}) async {
  final store = context.read<Store>();
  final p = product ?? Product(name: '');
  final name = TextEditingController(text: p.name);
  final unit = TextEditingController(text: p.unit);
  final buy = TextEditingController(text: p.buyPrice > 0 ? fmtInput(p.buyPrice) : '');
  final sell = TextEditingController(text: p.sellPrice > 0 ? fmtInput(p.sellPrice) : '');
  final minQ = TextEditingController(text: p.minQty > 0 ? _q(p.minQty) : '');
  final qty = TextEditingController(text: product == null ? '' : _q(p.qty));
  final ok = await showSheet<bool>(
    context,
    Builder(
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(product == null ? 'Yangi mahsulot' : 'Mahsulot', style: Theme.of(ctx).textTheme.titleLarge)),
          if (product != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.expense),
              onPressed: () async {
                if (await confirm(ctx, "Mahsulot o'chirilsinmi?") && ctx.mounted) {
                  await store.remove(p);
                  if (ctx.mounted) Navigator.pop(ctx, false);
                }
              },
            ),
        ]),
        Gap.m,
        TextField(controller: name, autofocus: product == null, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Nomi')),
        Gap.s,
        Row(children: [
          Expanded(
            child: TextField(
              controller: qty,
              enabled: product == null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: product == null ? 'Boshlang\'ich qoldiq' : 'Qoldiq (kirim/sotuv orqali)'),
            ),
          ),
          Gap.s,
          SizedBox(width: 110, child: TextField(controller: unit, decoration: const InputDecoration(labelText: 'Birlik'))),
        ]),
        Gap.s,
        Row(children: [
          Expanded(child: TextField(controller: buy, keyboardType: TextInputType.number, inputFormatters: [ThousandsFormatter()], decoration: const InputDecoration(labelText: 'Olish narxi'))),
          Gap.s,
          Expanded(child: TextField(controller: sell, keyboardType: TextInputType.number, inputFormatters: [ThousandsFormatter()], decoration: const InputDecoration(labelText: 'Sotish narxi'))),
        ]),
        Gap.s,
        TextField(
          controller: minQ,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Ogohlantirish chegarasi (min. qoldiq)'),
        ),
        Gap.l,
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
      ]),
    ),
  );
  if (ok == true && name.text.trim().isNotEmpty) {
    p.name = name.text.trim();
    p.unit = unit.text.trim().isEmpty ? 'dona' : unit.text.trim();
    p.buyPrice = parseAmountInput(buy.text) ?? 0;
    p.sellPrice = parseAmountInput(sell.text) ?? 0;
    p.minQty = parseAmountInput(minQ.text) ?? 0;
    if (product == null) p.qty = parseAmountInput(qty.text) ?? 0;
    await store.save(p);
  }
  for (final c in [name, unit, buy, sell, minQ, qty]) {
    c.dispose();
  }
}

Future<void> openMoveForm(BuildContext context, Product p, StockKind kind) async {
  final store = context.read<Store>();
  final qty = TextEditingController(text: '1');
  final price = TextEditingController(text: fmtInput(kind == StockKind.inbound ? p.buyPrice : p.sellPrice));
  final customer = TextEditingController();
  var recordMoney = true;
  final title = switch (kind) {
    StockKind.inbound => 'Kirim: ${p.name}',
    StockKind.sale => 'Sotuv: ${p.name}',
    StockKind.credit => 'Nasiyaga: ${p.name}',
  };
  final ok = await showSheet<bool>(
    context,
    StatefulBuilder(
      builder: (ctx, setS) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: Theme.of(ctx).textTheme.titleLarge),
        Gap.m,
        Row(children: [
          Expanded(
            child: TextField(
              controller: qty,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Miqdor', suffixText: p.unit),
            ),
          ),
          Gap.s,
          Expanded(
            child: TextField(
              controller: price,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsFormatter()],
              decoration: InputDecoration(labelText: 'Narx (1 ${p.unit})', suffixText: currencySymbol(store.currency)),
            ),
          ),
        ]),
        if (kind == StockKind.credit) ...[
          Gap.s,
          TextField(controller: customer, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Mijoz ismi')),
        ],
        if (kind != StockKind.credit)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: recordMoney,
            onChanged: (v) => setS(() => recordMoney = v),
            title: Text(kind == StockKind.inbound ? 'Xarajat sifatida yozish' : 'Daromad sifatida yozish'),
          ),
        if (kind == StockKind.sale && (parseAmountInput(qty.text) ?? 0) > p.qty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text("Omborda yetarli emas — qoldiq manfiy bo'ladi", style: TextStyle(color: AppColors.expense)),
          ),
        Gap.m,
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
      ]),
    ),
  );
  final q = parseAmountInput(qty.text) ?? 0;
  final pr = parseAmountInput(price.text) ?? 0;
  final cust = customer.text.trim();
  qty.dispose();
  price.dispose();
  customer.dispose();
  if (ok == true && q > 0) {
    await store.addStockMove(
      StockMove(productId: p.id, type: kind, qty: q, price: pr, customer: cust),
      recordMoney: kind == StockKind.credit || recordMoney,
    );
  }
}
