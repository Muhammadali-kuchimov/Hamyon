import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';

// ═════════════════════════ Hisoblar ekrani ═════════════════════════

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final cur = store.currency;
    final active = store.activeAccounts;
    final archived = store.accounts.where((a) => a.archived).toList();
    final transfers = store.transfers;
    String show(double v, String c) => store.hideBalance ? '••••••' : fmtMoney(v, c);

    return Scaffold(
      appBar: AppBar(title: const Text("Hisoblar va o'tkazmalar")),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
        children: [
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Jami pulingiz', style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(show(store.totalBalance, cur),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -1)),
              ),
              Gap.m,
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => openTransferForm(context),
                    icon: const Icon(Icons.compare_arrows_rounded),
                    label: const Text("O'tkazma"),
                  ),
                ),
                Gap.s,
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openAccountForm(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Hisob'),
                  ),
                ),
              ]),
            ]),
          ),
          const SectionTitle('Hisoblar'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(children: [
              for (final a in active)
                _AccountRow(account: a, balance: show(store.accountBalance(a), a.currency), onTap: () => openAccountForm(context, account: a)),
            ]),
          ),
          if (archived.isNotEmpty) ...[
            const SectionTitle('Arxiv'),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final a in archived)
                  Opacity(
                    opacity: 0.6,
                    child: _AccountRow(account: a, balance: show(store.accountBalance(a), a.currency), onTap: () => openAccountForm(context, account: a)),
                  ),
              ]),
            ),
          ],
          SectionTitle("O'tkazmalar tarixi", action: "+ Yangi", onAction: () => openTransferForm(context)),
          if (transfers.isEmpty)
            const EmptyState(
              emoji: '🔁',
              title: "Hali o'tkazma yo'q",
              subtitle: "Masalan, kartadan naqd yechsangiz yoki Humo'dan Uzcard'ga o'tkazsangiz shu yerda yozing",
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: groupByDay<Transfer>(
                  transfers,
                  (t) => t.dateTime,
                  (t) => TransferTile(t, onTap: () => openTransferForm(context, transfer: t)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  final Account account;
  final String balance;
  final VoidCallback onTap;
  const _AccountRow({required this.account, required this.balance, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(children: [
            Bubble(emoji: account.emoji, color: Color(account.color)),
            Gap.s,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(account.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                Text(account.currency, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
              ]),
            ),
            Text(balance, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}

class TransferTile extends StatelessWidget {
  final Transfer t;
  final VoidCallback? onTap;
  const TransferTile(this.t, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final from = store.accountOf(t.fromId);
    final to = store.accountOf(t.toId);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final sub = [
      fmtTime(t.dateTime),
      if (t.fee > 0) 'komissiya ${fmtMoney(t.fee, from.currency)}',
      if (t.note.isNotEmpty) t.note,
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(children: [
          const Bubble(icon: Icons.compare_arrows_rounded, color: AppColors.task),
          Gap.s,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${from.emoji} ${from.name} → ${to.emoji} ${to.name}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 13)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmtMoney(t.amount, from.currency), style: const TextStyle(fontWeight: FontWeight.w700)),
            if (from.currency != to.currency)
              Text('→ ${fmtMoney(t.toAmount, to.currency)}', style: TextStyle(color: muted, fontSize: 12)),
          ]),
        ]),
      ),
    );
  }
}

/// Moliya ekranidagi hisoblar qatori: qoldiqlar va tezkor o'tkazma tugmasi.
class AccountsStrip extends StatelessWidget {
  const AccountsStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final list = store.activeAccounts;
    return SizedBox(
      height: 74,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final a in list)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 150,
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  onTap: () => push(context, const AccountsScreen()),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${a.emoji} ${a.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        store.hideBalance ? '••••' : fmtMoney(store.accountBalance(a), a.currency),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          SizedBox(
            width: 110,
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              color: cs.primary,
              onTap: () => openTransferForm(context),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.compare_arrows_rounded, color: cs.onPrimary),
                Text("O'tkazma", style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════ Hisob formasi ═════════════════════════

Future<void> openAccountForm(BuildContext context, {Account? account}) => showSheet(
      context,
      AccountForm(
        account: account ?? Account(name: '', currency: context.read<Store>().currency, order: context.read<Store>().accounts.length),
        isNew: account == null,
      ),
    );

class AccountForm extends StatefulWidget {
  final Account account;
  final bool isNew;
  const AccountForm({super.key, required this.account, required this.isNew});

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  late final Account a = widget.account;
  late final _name = TextEditingController(text: a.name);
  late final _initial = TextEditingController(text: a.initialBalance != 0 ? fmtInput(a.initialBalance) : '');

  @override
  void dispose() {
    _name.dispose();
    _initial.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      toast(context, 'Hisob nomini kiriting');
      return;
    }
    a.name = _name.text.trim();
    a.initialBalance = parseAmountInput(_initial.text) ?? 0;
    await context.read<Store>().save(a);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final store = context.read<Store>();
    if (a.id == Account.cashId) {
      toast(context, "Asosiy naqd hisobni o'chirib bo'lmaydi");
      return;
    }
    if (store.accountInUse(a)) {
      final ok = await confirm(context, 'Hisob arxivlansinmi?',
          body: "Bu hisobda yozuvlar bor, shuning uchun u o'chirilmaydi, arxivga o'tkaziladi. Qoldig'i jami summada hisoblanaveradi.",
          ok: 'Arxivlash');
      if (!ok) return;
      a.archived = true;
      await store.save(a);
    } else {
      if (!await confirm(context, "Hisob o'chirilsinmi?")) return;
      await store.remove(a);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(children: [
          Expanded(child: Text(widget.isNew ? 'Yangi hisob' : 'Hisobni tahrirlash', style: Theme.of(context).textTheme.titleLarge)),
          if (!widget.isNew && a.archived)
            TextButton(
              onPressed: () async {
                a.archived = false;
                await context.read<Store>().save(a);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Arxivdan chiqarish'),
            ),
          if (!widget.isNew && !a.archived && a.id != Account.cashId)
            IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded, color: AppColors.expense)),
        ]),
      ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in accountPresets)
          ChoiceChip(
            avatar: Text(p.$1),
            label: Text(p.$2),
            selected: a.name == p.$2,
            onSelected: (_) => setState(() {
              a.emoji = p.$1;
              a.color = p.$3;
              a.name = p.$2;
              _name.text = p.$2;
              if (p.$2 == 'Visa / Mastercard' && widget.isNew) a.currency = 'USD';
            }),
          ),
      ]),
      Gap.m,
      TextField(
        controller: _name,
        decoration: const InputDecoration(hintText: 'Nomi (masalan, «Kapitalbank Humo»)'),
        onChanged: (v) => a.name = v,
      ),
      Gap.m,
      Text('Valyuta', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Gap.xs,
      Wrap(spacing: 6, children: [
        for (final c in currencies)
          ChoiceChip(
            label: Text(c),
            selected: a.currency == c,
            onSelected: (_) => setState(() => a.currency = c),
            visualDensity: VisualDensity.compact,
          ),
      ]),
      Gap.m,
      Text("Boshlang'ich qoldiq", style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      AmountField(controller: _initial, currency: a.currency),
      Gap.xs,
      Text("Hozir shu hisobda qancha pul borligini yozing. Keyingi xarajat, daromad va o'tkazmalar shunga qo'shiladi.",
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
      Gap.l,
      FilledButton(onPressed: _save, child: const Text('Saqlash')),
    ]);
  }
}

// ═════════════════════════ O'tkazma formasi ═════════════════════════

Future<void> openTransferForm(BuildContext context, {Transfer? transfer, String? fromId, String? toId, double? amount}) async {
  final store = context.read<Store>();
  if (transfer == null && store.activeAccounts.length < 2) {
    toast(context, "O'tkazma uchun kamida 2 ta hisob kerak. Avval hisob qo'shing.");
    await openAccountForm(context);
    if (!context.mounted || store.activeAccounts.length < 2) return;
  }
  final acc = store.activeAccounts;
  final from = fromId ?? store.lastAccountId;
  final to = toId ?? acc.firstWhere((a) => a.id != from, orElse: () => acc.last).id;
  if (!context.mounted) return;
  await showSheet(
    context,
    TransferForm(
      transfer: transfer ?? Transfer(fromId: from, toId: to, amount: amount ?? 0),
      isNew: transfer == null,
    ),
  );
}

class TransferForm extends StatefulWidget {
  final Transfer transfer;
  final bool isNew;
  const TransferForm({super.key, required this.transfer, required this.isNew});

  @override
  State<TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends State<TransferForm> {
  late final Transfer t = widget.transfer;
  late final _amount = TextEditingController(text: t.amount > 0 ? fmtInput(t.amount) : '');
  late final _toAmount = TextEditingController(text: t.toAmount > 0 ? fmtInput(t.toAmount) : '');
  late final _fee = TextEditingController(text: t.fee > 0 ? fmtInput(t.fee) : '');
  late final _note = TextEditingController(text: t.note);
  late bool _toEdited = !widget.isNew;

  @override
  void dispose() {
    _amount.dispose();
    _toAmount.dispose();
    _fee.dispose();
    _note.dispose();
    super.dispose();
  }

  void _recalcTo() {
    if (_toEdited) return;
    final store = context.read<Store>();
    final v = parseAmountInput(_amount.text);
    final from = store.accountOf(t.fromId), to = store.accountOf(t.toId);
    _toAmount.text = v == null || v <= 0 ? '' : fmtInput(store.convert(v, from.currency, to.currency));
  }

  Future<void> _save() async {
    final store = context.read<Store>();
    final from = store.accountOf(t.fromId), to = store.accountOf(t.toId);
    final v = parseAmountInput(_amount.text);
    if (from.id == to.id) {
      toast(context, 'Ikki xil hisobni tanlang');
      return;
    }
    if (v == null || v <= 0) {
      toast(context, 'Summani kiriting');
      return;
    }
    final fee = parseAmountInput(_fee.text) ?? 0;
    if (fee < 0) {
      toast(context, "Komissiya manfiy bo'lmaydi");
      return;
    }
    t.amount = v;
    t.toAmount = from.currency == to.currency ? v : (parseAmountInput(_toAmount.text) ?? store.convert(v, from.currency, to.currency));
    t.fee = fee;
    t.note = _note.text.trim();
    store.lastAccountId = from.id;
    await store.saveTransfer(t);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final store = context.read<Store>();
    if (!await confirm(context, "O'tkazma o'chirilsinmi?")) return;
    await store.removeTransfer(t);
    if (mounted) Navigator.pop(context);
  }

  Widget _picker(String label, String selected, ValueChanged<String> onPick, List<Account> list) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          Gap.xs,
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in list)
              ChoiceChip(
                avatar: Text(a.emoji),
                label: Text(a.name),
                selected: selected == a.id,
                onSelected: (_) => onPick(a.id),
              ),
          ]),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final from = store.accountOf(t.fromId), to = store.accountOf(t.toId);
    final list = [
      ...store.activeAccounts,
      // tahrirlashda arxivdagi hisob ham ko'rinib tursin
      for (final id in {t.fromId, t.toId})
        if (!store.activeAccounts.any((a) => a.id == store.accountOf(id).id)) store.accountOf(id),
    ];
    final diffCur = from.currency != to.currency;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(children: [
          Expanded(child: Text(widget.isNew ? "Yangi o'tkazma" : "O'tkazmani tahrirlash", style: Theme.of(context).textTheme.titleLarge)),
          if (!widget.isNew) IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded, color: AppColors.expense)),
        ]),
      ),
      _picker('Qayerdan', from.id, (id) => setState(() {
            t.fromId = id;
            _recalcTo();
          }), list),
      Center(
        child: IconButton(
          tooltip: 'Almashtirish',
          onPressed: () => setState(() {
            final f = t.fromId;
            t.fromId = t.toId;
            t.toId = f;
            _recalcTo();
          }),
          icon: const Icon(Icons.swap_vert_rounded),
        ),
      ),
      _picker('Qayerga', to.id, (id) => setState(() {
            t.toId = id;
            _recalcTo();
          }), list),
      Gap.m,
      AmountField(controller: _amount, currency: from.currency, autofocus: widget.isNew && t.amount == 0),
      Text("${from.name}: ${fmtMoney(store.accountBalance(from), from.currency)} bor", style: TextStyle(color: muted, fontSize: 12)),
      if (diffCur) ...[
        Gap.m,
        Text('${to.name} hisobiga tushadi', style: TextStyle(color: muted)),
        TextField(
          controller: _toAmount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [ThousandsFormatter()],
          onChanged: (_) => _toEdited = true,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          decoration: InputDecoration(hintText: '0', suffixText: currencySymbol(to.currency)),
        ),
        Text('Kurs sozlamalardan olinadi, haqiqiy summani o\'zingiz tuzatishingiz mumkin', style: TextStyle(color: muted, fontSize: 12)),
      ],
      Gap.m,
      TextField(
        controller: _fee,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsFormatter()],
        decoration: InputDecoration(hintText: 'Komissiya (ixtiyoriy)', suffixText: currencySymbol(from.currency)),
      ),
      Gap.s,
      TextField(controller: _note, decoration: const InputDecoration(hintText: 'Izoh (ixtiyoriy)')),
      Gap.s,
      PickTile(
        icon: Icons.calendar_today_rounded,
        label: fmtDue(t.dateTime),
        onTap: () async {
          final d = await pickDateTime(context, t.dateTime);
          if (d != null) setState(() => t.date = d.millisecondsSinceEpoch);
        },
      ),
      Gap.l,
      FilledButton(onPressed: _save, child: Text(widget.isNew ? "O'tkazish" : 'Saqlash')),
    ]);
  }
}
