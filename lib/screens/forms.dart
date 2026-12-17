import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'accounts.dart';

Widget _header(BuildContext context, String title, {VoidCallback? onDelete}) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        if (onDelete != null)
          IconButton(onPressed: onDelete, icon: const Icon(CupertinoIcons.trash, color: AppColors.expense)),
      ]),
    );

Future<void> _deleteAndClose(BuildContext context, Entity e, String what) async {
  final store = context.read<Store>();
  if (!await confirm(context, "$what o'chirilsinmi?")) return;
  await store.remove(e);
  if (context.mounted) Navigator.pop(context);
}

// ═════════════════════════ Xarajat / daromad ═════════════════════════

Future<void> openTxnForm(BuildContext context,
    {Txn? txn, TxnType type = TxnType.expense, double? amount, String? category, String? note, String? currency, int? date, String source = 'manual'}) {
  final store = context.read<Store>();
  // O'tkazma komissiyasi — o'tkazmaning o'zi orqali tahrirlanadi.
  if (txn != null && txn.source == 'transfer') {
    final tr = store.transferOf(txn.id);
    if (tr != null) return openTransferForm(context, transfer: tr);
  }
  final acc = store.accountOf(store.lastAccountId);
  return showSheet(
    context,
    TxnForm(
      txn: txn ??
          Txn(
            type: type,
            amount: amount ?? 0,
            currency: currency ?? acc.currency,
            categoryId: category ?? (type == TxnType.income ? 'salary' : 'food'),
            note: note ?? '',
            date: date,
            source: source,
            accountId: acc.id,
          ),
      isNew: txn == null,
    ),
  );
}

class TxnForm extends StatefulWidget {
  final Txn txn;
  final bool isNew;
  const TxnForm({super.key, required this.txn, required this.isNew});

  @override
  State<TxnForm> createState() => _TxnFormState();
}

class _TxnFormState extends State<TxnForm> {
  late final Txn t = widget.txn;
  late final _amount = TextEditingController(text: t.amount > 0 ? fmtInput(t.amount) : '');
  late final _note = TextEditingController(text: t.note);

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = parseAmountInput(_amount.text);
    if (v == null || v <= 0) { toast(context, 'Summani kiriting'); return; }
    t.amount = v;
    t.note = _note.text.trim();
    final store = context.read<Store>();
    if (widget.isNew) store.lastAccountId = store.accountIdOf(t);
    await store.save(t);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cats = store.categoriesOf(t.type);
    if (!cats.any((c) => c.id == t.categoryId) && cats.isNotEmpty) t.categoryId = cats.first.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, widget.isNew ? 'Yangi yozuv' : 'Tahrirlash',
            onDelete: widget.isNew ? null : () => _deleteAndClose(context, t, 'Yozuv')),
        SegmentTabs(
          labels: const ['Xarajat', 'Daromad'],
          index: t.type == TxnType.expense ? 0 : 1,
          onChanged: (i) => setState(() => t.type = i == 0 ? TxnType.expense : TxnType.income),
        ),
        Gap.m,
        AmountField(controller: _amount, currency: t.currency, autofocus: widget.isNew && t.amount == 0),
        Gap.s,
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final c in currencies)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(c),
                    selected: t.currency == c,
                    onSelected: (_) => setState(() => t.currency = c),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
        ),
        if (store.activeAccounts.length > 1) ...[
          Gap.m,
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final a in store.activeAccounts)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      avatar: Text(a.emoji),
                      label: Text(a.name),
                      selected: store.accountIdOf(t) == a.id,
                      onSelected: (_) => setState(() {
                        t.accountId = a.id;
                        t.currency = a.currency;
                      }),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
        ],
        Gap.m,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in cats)
              ChoiceChip(
                avatar: CategoryIcon(c, size: 22),
                label: Text(c.name),
                selected: t.categoryId == c.id,
                onSelected: (_) => setState(() => t.categoryId = c.id),
              ),
          ],
        ),
        Gap.m,
        TextField(controller: _note, decoration: const InputDecoration(hintText: 'Izoh (ixtiyoriy)')),
        Gap.s,
        PickTile(
          icon: CupertinoIcons.calendar_today,
          label: fmtDue(t.dateTime),
          onTap: () async {
            final d = await pickDateTime(context, t.dateTime);
            if (d != null) setState(() => t.date = d.millisecondsSinceEpoch);
          },
        ),
        Gap.l,
        FilledButton(onPressed: _save, child: const Text('Saqlash')),
      ],
    );
  }
}

// ═════════════════════════ Qarz ═════════════════════════

Future<void> openDebtForm(BuildContext context, {Debt? debt, String? person, double? amount, bool took = false, String note = '', int? dueDate}) =>
    showSheet(
      context,
      DebtForm(
        debt: debt ??
            Debt(
              person: person ?? '',
              amount: amount ?? 0,
              currency: context.read<Store>().currency,
              direction: took ? DebtDirection.took : DebtDirection.gave,
              note: note,
              dueDate: dueDate,
            ),
        isNew: debt == null,
      ),
    );

class DebtForm extends StatefulWidget {
  final Debt debt;
  final bool isNew;
  const DebtForm({super.key, required this.debt, required this.isNew});

  @override
  State<DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends State<DebtForm> {
  late final Debt d = widget.debt;
  late final _person = TextEditingController(text: d.person);
  late final _amount = TextEditingController(text: d.amount > 0 ? fmtInput(d.amount) : '');
  late final _note = TextEditingController(text: d.note);

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = parseAmountInput(_amount.text);
    if (_person.text.trim().isEmpty) { toast(context, 'Kim bilan?'); return; }
    if (v == null || v <= 0) { toast(context, 'Summani kiriting'); return; }
    d.person = _person.text.trim();
    d.amount = v;
    d.note = _note.text.trim();
    await context.read<Store>().save(d);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, widget.isNew ? 'Qarz' : 'Qarzni tahrirlash',
            onDelete: widget.isNew ? null : () => _deleteAndClose(context, d, 'Qarz')),
        SegmentTabs(
          labels: const ['Men berdim', 'Men oldim'],
          index: d.direction == DebtDirection.gave ? 0 : 1,
          onChanged: (i) => setState(() => d.direction = i == 0 ? DebtDirection.gave : DebtDirection.took),
        ),
        Gap.m,
        TextField(
          controller: _person,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Ism', prefixIcon: Icon(CupertinoIcons.person)),
        ),
        Gap.s,
        AmountField(controller: _amount, currency: d.currency, autofocus: widget.isNew && d.person.isNotEmpty && d.amount == 0),
        Gap.s,
        TextField(controller: _note, decoration: const InputDecoration(hintText: 'Izoh (ixtiyoriy)')),
        Gap.s,
        PickTile(
          icon: CupertinoIcons.calendar_badge_plus,
          label: d.dueDate == null ? 'Qaytarish muddati (ixtiyoriy)' : 'Muddat: ${fmtDate(DateTime.fromMillisecondsSinceEpoch(d.dueDate!))}',
          trailing: d.dueDate == null
              ? null
              : IconButton(icon: const Icon(CupertinoIcons.xmark), onPressed: () => setState(() => d.dueDate = null)),
          onTap: () async {
            final now = DateTime.now();
            final p = await pickDateTime(context, now.add(const Duration(days: 7)), withTime: false);
            if (p != null) setState(() => d.dueDate = p.millisecondsSinceEpoch);
          },
        ),
        Gap.l,
        FilledButton(onPressed: _save, child: const Text('Saqlash')),
      ],
    );
  }
}

Future<void> openRepay(BuildContext context, Debt d, {double? amount}) async {
  final c = TextEditingController(text: fmtInput(amount ?? d.left));
  final ok = await showSheet<bool>(
    context,
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(context, d.direction == DebtDirection.gave ? '${d.person} qaytardi' : '${d.person}ga qaytardim'),
      AmountField(controller: c, currency: d.currency, autofocus: true),
      Gap.s,
      Text('Qolgan: ${fmtMoney(d.left, d.currency)}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Gap.l,
      Builder(builder: (ctx) => FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tasdiqlash'))),
    ]),
  );
  final v = parseAmountInput(c.text);
  disposeLater(c);
  if (ok == true && v != null && v > 0 && context.mounted) {
    await context.read<Store>().repayDebt(d, v);
  }
}

// ═════════════════════════ Vazifa ═════════════════════════

Future<void> openTaskForm(BuildContext context, {TaskItem? task, String title = '', int? dueAt, double? amount}) => showSheet(
      context,
      TaskForm(task: task ?? TaskItem(title: title, dueAt: dueAt, amount: amount), isNew: task == null),
    );

class TaskForm extends StatefulWidget {
  final TaskItem task;
  final bool isNew;
  const TaskForm({super.key, required this.task, required this.isNew});

  @override
  State<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<TaskForm> {
  late final TaskItem t = widget.task;
  late final _title = TextEditingController(text: t.title);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) { toast(context, 'Vazifani yozing'); return; }
    t.title = _title.text.trim();
    await context.read<Store>().save(t);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final quick = <(String, DateTime)>[
      ('1 soatdan keyin', DateTime.now().add(const Duration(hours: 1))),
      ('Bugun 19:00', _at(0, 19)),
      ('Ertaga 9:00', _at(1, 9)),
      ('Dushanba 9:00', _nextMonday()),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, widget.isNew ? 'Vazifa / eslatma' : 'Vazifani tahrirlash',
            onDelete: widget.isNew ? null : () => _deleteAndClose(context, t, 'Vazifa')),
        TextField(
          controller: _title,
          autofocus: widget.isNew && t.title.isEmpty,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Masalan: Dorixonaga borish'),
        ),
        Gap.m,
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final q in quick)
            ActionChip(label: Text(q.$1), onPressed: () => setState(() => t.dueAt = q.$2.millisecondsSinceEpoch)),
        ]),
        Gap.s,
        PickTile(
          icon: CupertinoIcons.alarm,
          label: t.due == null ? 'Vaqt belgilash' : fmtDue(t.due!),
          trailing: t.due == null ? null : IconButton(icon: const Icon(CupertinoIcons.xmark), onPressed: () => setState(() => t.dueAt = null)),
          onTap: () async {
            final d = await pickDateTime(context, t.due ?? DateTime.now().add(const Duration(hours: 1)));
            if (d != null) setState(() => t.dueAt = d.millisecondsSinceEpoch);
          },
        ),
        Gap.xs,
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: t.remind,
          onChanged: (v) => setState(() => t.remind = v),
          title: const Text('Bildirishnoma bilan eslatish'),
        ),
        Gap.m,
        FilledButton(onPressed: _save, child: const Text('Saqlash')),
      ],
    );
  }

  DateTime _at(int days, int hour) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + days, hour);
  }

  DateTime _nextMonday() {
    final n = DateTime.now();
    final diff = (8 - n.weekday) % 7;
    return DateTime(n.year, n.month, n.day + (diff == 0 ? 7 : diff), 9);
  }
}

// ═════════════════════════ Maqsad ═════════════════════════

Future<void> openGoalForm(BuildContext context, {Goal? goal}) =>
    showSheet(context, GoalForm(goal: goal ?? Goal(title: '', target: 0), isNew: goal == null));

class GoalForm extends StatefulWidget {
  final Goal goal;
  final bool isNew;
  const GoalForm({super.key, required this.goal, required this.isNew});

  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> {
  late final Goal g = widget.goal;
  late final _title = TextEditingController(text: g.title);
  late final _target = TextEditingController(text: g.target > 0 ? fmtInput(g.target) : '');
  static const _emojis = ['🎯', '🏠', '🚗', '💍', '✈️', '📱', '💻', '🎓', '🕌', '👶', '🛋️', '💰'];

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = parseAmountInput(_target.text);
    if (_title.text.trim().isEmpty) { toast(context, 'Maqsad nomi'); return; }
    if (v == null || v <= 0) { toast(context, 'Kerakli summa'); return; }
    g.title = _title.text.trim();
    g.target = v;
    await context.read<Store>().save(g);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cur = context.read<Store>().currency;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(context, widget.isNew ? 'Yangi maqsad' : 'Maqsad',
          onDelete: widget.isNew ? null : () => _deleteAndClose(context, g, 'Maqsad')),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in _emojis)
          ChoiceChip(label: Text(e, style: const TextStyle(fontSize: 18)), selected: g.emoji == e, onSelected: (_) => setState(() => g.emoji = e)),
      ]),
      Gap.m,
      TextField(controller: _title, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Masalan: Yangi noutbuk')),
      Gap.s,
      AmountField(controller: _target, currency: cur, hint: 'Kerakli summa'),
      Gap.s,
      PickTile(
        icon: CupertinoIcons.flag_fill,
        label: g.deadline == null ? 'Muddat (ixtiyoriy)' : 'Muddat: ${fmtDate(DateTime.fromMillisecondsSinceEpoch(g.deadline!))}',
        onTap: () async {
          final d = await pickDateTime(context, DateTime.now().add(const Duration(days: 90)), withTime: false);
          if (d != null) setState(() => g.deadline = d.millisecondsSinceEpoch);
        },
      ),
      Gap.l,
      FilledButton(onPressed: _save, child: const Text('Saqlash')),
    ]);
  }
}

Future<void> openGoalDeposit(BuildContext context, Goal g, {bool withdraw = false}) async {
  final store = context.read<Store>();
  final c = TextEditingController();
  final ok = await showSheet<bool>(
    context,
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(context, withdraw ? 'Maqsaddan olish' : "Maqsadga qo'shish"),
      AmountField(controller: c, currency: store.currency, autofocus: true),
      Gap.l,
      Builder(builder: (ctx) => FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tasdiqlash'))),
    ]),
  );
  final v = parseAmountInput(c.text);
  disposeLater(c);
  if (ok == true && v != null && v > 0) {
    g.saved = (g.saved + (withdraw ? -v : v)).clamp(0, double.infinity).toDouble();
    await store.save(g);
  }
}

// ═════════════════════════ Odat ═════════════════════════

Future<void> openHabitForm(BuildContext context, {Habit? habit}) async {
  final h = habit ?? Habit(title: '');
  final c = TextEditingController(text: h.title);
  const emojis = ['🔥', '📖', '🏃', '💧', '🕌', '🧘', '💪', '🥗', '😴', '🚭', '💵', '✍️'];
  final ok = await showSheet<bool>(
    context,
    StatefulBuilder(
      builder: (ctx, setS) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _header(ctx, habit == null ? 'Yangi odat' : 'Odat',
            onDelete: habit == null ? null : () => _deleteAndClose(ctx, h, 'Odat')),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final e in emojis)
            ChoiceChip(label: Text(e, style: const TextStyle(fontSize: 18)), selected: h.emoji == e, onSelected: (_) => setS(() => h.emoji = e)),
        ]),
        Gap.m,
        TextField(controller: c, autofocus: habit == null, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Masalan: Har kuni 10 000 qadam')),
        Gap.l,
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
      ]),
    ),
  );
  final title = c.text.trim();
  disposeLater(c);
  if (ok == true && title.isNotEmpty && context.mounted) {
    h.title = title;
    await context.read<Store>().save(h);
  }
}

// ═════════════════════════ Taqvim tadbiri ═════════════════════════

Future<void> openEventForm(BuildContext context, {CalEvent? event, DateTime? day}) async {
  final d0 = day ?? DateTime.now();
  final e = event ?? CalEvent(title: '', date: DateTime(d0.year, d0.month, d0.day, 10).millisecondsSinceEpoch);
  final c = TextEditingController(text: e.title);
  final ok = await showSheet<bool>(
    context,
    StatefulBuilder(
      builder: (ctx, setS) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _header(ctx, event == null ? 'Yangi tadbir' : 'Tadbir',
            onDelete: event == null ? null : () => _deleteAndClose(ctx, e, 'Tadbir')),
        SegmentTabs(
          labels: const ['Tadbir', 'Uchrashuv', "Tug'ilgan kun"],
          index: e.type.index,
          onChanged: (i) => setS(() {
            e.type = EventKind.values[i];
            if (e.type == EventKind.birthday) e.yearly = true;
          }),
        ),
        Gap.m,
        TextField(controller: c, autofocus: event == null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: e.type == EventKind.birthday ? 'Kimning?' : 'Nomi')),
        Gap.s,
        PickTile(
          icon: CupertinoIcons.clock,
          label: e.type == EventKind.birthday ? fmtDate(e.dateTime, withYear: true) : fmtDue(e.dateTime),
          onTap: () async {
            final p = await pickDateTime(ctx, e.dateTime, withTime: e.type != EventKind.birthday);
            if (p != null) setS(() => e.date = p.millisecondsSinceEpoch);
          },
        ),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: e.yearly, onChanged: (v) => setS(() => e.yearly = v), title: const Text('Har yili takrorlash')),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: e.remind, onChanged: (v) => setS(() => e.remind = v), title: const Text('Eslatish')),
        Gap.m,
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
      ]),
    ),
  );
  final title = c.text.trim();
  disposeLater(c);
  if (ok == true && title.isNotEmpty && context.mounted) {
    e.title = title;
    await context.read<Store>().save(e);
  }
}

// ═════════════════════════ Toifa byudjeti ═════════════════════════

Future<void> openCategoryForm(BuildContext context, {TxnCategory? category, TxnType type = TxnType.expense}) async {
  final store = context.read<Store>();
  final cat = category ?? TxnCategory(name: '', emoji: '📌', type: type, color: 0xFF94A3B8);
  final name = TextEditingController(text: cat.name);
  final emoji = TextEditingController(text: cat.emoji);
  final limit = TextEditingController(text: cat.monthlyLimit > 0 ? fmtInput(cat.monthlyLimit) : '');
  const colors = [0xFFF97316, 0xFFFACC15, 0xFF38BDF8, 0xFFA78BFA, 0xFFF472B6, 0xFF34D399, 0xFF60A5FA, 0xFFE879F9, 0xFFF87171, 0xFF94A3B8];
  final ok = await showSheet<bool>(
    context,
    StatefulBuilder(
      builder: (ctx, setS) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _header(ctx, category == null ? 'Yangi toifa' : 'Toifa',
            onDelete: category == null ? null : () => _deleteAndClose(ctx, cat, 'Toifa')),
        Row(children: [
          SizedBox(width: 72, child: TextField(controller: emoji, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22))),
          Gap.s,
          Expanded(child: TextField(controller: name, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Nomi'))),
        ]),
        Gap.m,
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final col in colors)
            GestureDetector(
              onTap: () => setS(() => cat.color = col),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: Color(col),
                child: cat.color == col ? const Icon(CupertinoIcons.checkmark, size: 18, color: Colors.black) : null,
              ),
            ),
        ]),
        if (cat.type == TxnType.expense) ...[
          Gap.m,
          Text('Oylik limit (byudjet)', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
          Gap.xs,
          AmountField(controller: limit, currency: store.currency, hint: 'Cheklovsiz'),
        ],
        Gap.l,
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
      ]),
    ),
  );
  if (ok == true && name.text.trim().isNotEmpty) {
    cat.name = name.text.trim();
    cat.emoji = emoji.text.trim().isEmpty ? '📌' : emoji.text.trim();
    cat.monthlyLimit = parseAmountInput(limit.text) ?? 0;
    await store.save(cat);
  }
  disposeLater(name);
  disposeLater(emoji);
  disposeLater(limit);
}
