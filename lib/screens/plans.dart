import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'forms.dart';

class PlansScreen extends StatefulWidget {
  final int initialTab;
  final bool standalone;
  const PlansScreen({super.key, this.initialTab = 0, this.standalone = false});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  late int _tab = widget.initialTab;
  DateTime _day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Row(children: [
            if (widget.standalone) const BackButton(),
            Expanded(child: Text('Rejalar', style: Theme.of(context).textTheme.headlineLarge)),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white),
              onPressed: () => switch (_tab) {
                0 => openTaskForm(context),
                1 => openEventForm(context, day: _day),
                _ => openHabitForm(context),
              },
              icon: const Icon(CupertinoIcons.add),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
          child: SegmentTabs(labels: const ['Vazifalar', 'Taqvim', 'Odatlar'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        ),
        Expanded(
          child: switch (_tab) {
            0 => const _TasksTab(),
            1 => _CalendarTab(day: _day, onDay: (d) => setState(() => _day = d)),
            _ => const _HabitsTab(),
          },
        ),
      ]),
    );
    return widget.standalone ? Scaffold(body: body) : body;
  }
}

// ═════════════════════════ Vazifalar ═════════════════════════

class _TasksTab extends StatefulWidget {
  const _TasksTab();

  @override
  State<_TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<_TasksTab> {
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final now = DateTime.now();
    final all = store.tasks;
    final overdue = all.where((t) => t.overdue).toList();
    final today = all.where((t) => !t.done && !t.overdue && t.due != null && sameDay(t.due!, now)).toList();
    final later = all.where((t) => !t.done && t.due != null && !t.overdue && !sameDay(t.due!, now)).toList();
    final noDate = all.where((t) => !t.done && t.due == null).toList();
    final done = all.where((t) => t.done).toList();

    if (all.isEmpty) {
      return EmptyState(
        emoji: '✅',
        title: "Vazifalar yo'q",
        subtitle: '«Ertaga soat 9 da dorixonaga borish» deng — o\'z vaqtida eslatamiz',
        action: "Vazifa qo'shish",
        onAction: () => openTaskForm(context),
      );
    }

    Widget section(String title, List<TaskItem> items, {Color? color}) => items.isEmpty
        ? const SizedBox.shrink()
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
              child: Text('$title · ${items.length}', style: TextStyle(fontWeight: FontWeight.w700, color: color)),
            ),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [for (final t in items) _TaskRow(t)]),
            ),
          ]);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 120),
      children: [
        section("Muddati o'tgan", overdue, color: AppColors.expense),
        section('Bugun', today),
        section('Keyingi', later),
        section('Muddatsiz', noDate),
        if (done.isNotEmpty)
          TextButton(
            onPressed: () => setState(() => _showDone = !_showDone),
            child: Text(_showDone ? 'Bajarilganlarni yashirish' : 'Bajarilgan (${done.length})'),
          ),
        if (_showDone) section('Bajarilgan', done),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  final TaskItem t;
  const _TaskRow(this.t);

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Dismissible(
      key: ValueKey(t.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.expense.withValues(alpha: 0.2),
        child: const Icon(CupertinoIcons.trash, color: AppColors.expense),
      ),
      onDismissed: (_) => store.remove(t),
      child: ListTile(
        onTap: () => openTaskForm(context, task: t),
        leading: Checkbox(
          value: t.done,
          shape: const CircleBorder(),
          onChanged: (v) {
            t.done = v ?? false;
            store.save(t);
          },
        ),
        title: Text(
          t.title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: t.done ? TextDecoration.lineThrough : null,
            color: t.done ? muted : null,
          ),
        ),
        subtitle: t.due == null && t.amount == null
            ? null
            : Text(
                [if (t.due != null) fmtDue(t.due!), if (t.amount != null) fmtMoney(t.amount!, store.currency)].join(' · '),
                style: TextStyle(color: t.overdue ? AppColors.expense : muted),
              ),
        trailing: t.remind && t.due != null && !t.done ? Icon(CupertinoIcons.bell, size: 18, color: muted) : null,
      ),
    );
  }
}

// ═════════════════════════ Taqvim ═════════════════════════

class _CalendarTab extends StatefulWidget {
  final DateTime day;
  final ValueChanged<DateTime> onDay;
  const _CalendarTab({required this.day, required this.onDay});

  @override
  State<_CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<_CalendarTab> {
  late DateTime _month = DateTime(widget.day.year, widget.day.month);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final events = store.events;
    final tasks = store.tasks.where((t) => t.due != null).toList();
    final first = DateTime(_month.year, _month.month);
    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final now = DateTime.now();

    bool hasEvent(DateTime d) => events.any((e) => e.occursOn(d));
    bool hasTask(DateTime d) => tasks.any((t) => sameDay(t.due!, d));

    final dayEvents = events.where((e) => e.occursOn(widget.day)).toList();
    final dayTasks = tasks.where((t) => sameDay(t.due!, widget.day)).toList();
    final dayTxns = store.txns.where((t) => sameDay(t.dateTime, widget.day)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 120),
      children: [
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [
              IconButton(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)), icon: const Icon(CupertinoIcons.chevron_left)),
              Expanded(
                child: Text('${monthsUz[_month.month - 1]} ${_month.year}',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              ),
              IconButton(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)), icon: const Icon(CupertinoIcons.chevron_right)),
            ]),
            Row(children: [
              for (final w in weekdaysShortUz)
                Expanded(child: Center(child: Text(w, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)))),
            ]),
            Gap.xs,
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (var d = 1; d <= daysIn; d++)
                  Builder(builder: (_) {
                    final date = DateTime(_month.year, _month.month, d);
                    final sel = sameDay(date, widget.day);
                    final today = sameDay(date, now);
                    final ev = hasEvent(date);
                    final tk = hasTask(date);
                    return GestureDetector(
                      onTap: () => widget.onDay(date),
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: sel ? cs.primary : (today ? cs.surfaceContainerHighest : null),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('$d', style: TextStyle(fontWeight: FontWeight.w700, color: sel ? cs.onPrimary : null)),
                          const SizedBox(height: 2),
                          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            if (ev) _dot(sel ? cs.onPrimary : AppColors.goal),
                            if (tk) _dot(sel ? cs.onPrimary : AppColors.task),
                          ]),
                        ]),
                      ),
                    );
                  }),
              ],
            ),
          ]),
        ),
        SectionTitle(fmtDayLabel(widget.day)),
        if (dayEvents.isEmpty && dayTasks.isEmpty && dayTxns.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text("Bu kunda hech narsa yo'q", style: TextStyle(color: cs.onSurfaceVariant)),
          ),
        for (final e in dayEvents)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              onTap: () => openEventForm(context, event: e),
              child: Row(children: [
                IconTile(
                  icon: switch (e.type) { EventKind.birthday => CupertinoIcons.gift_fill, EventKind.meeting => CupertinoIcons.person_2_fill, EventKind.event => CupertinoIcons.calendar },
                  color: switch (e.type) { EventKind.birthday => AppColors.habit, EventKind.meeting => AppColors.task, EventKind.event => AppColors.expense },
                  size: 42,
                ),
                Gap.s,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      e.type == EventKind.birthday
                          ? "Tug'ilgan kun${e.yearly ? ' · har yili' : ''}"
                          : '${fmtTime(e.dateTime)}${e.yearly ? ' · har yili' : ''}',
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        if (dayTasks.isNotEmpty)
          AppCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final t in dayTasks) _TaskRow(t)])),
        if (dayTxns.isNotEmpty) ...[
          Gap.s,
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(children: [for (final t in dayTxns) TxnTile(t, onTap: () => openTxnForm(context, txn: t))]),
          ),
        ],
      ],
    );
  }

  Widget _dot(Color c) => Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(color: c, shape: BoxShape.circle));
}

// ═════════════════════════ Odatlar ═════════════════════════

class _HabitsTab extends StatelessWidget {
  const _HabitsTab();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final habits = store.habits;
    if (habits.isEmpty) {
      return EmptyState(
        emoji: '🔥',
        title: "Odat qo'shing",
        subtitle: "Har kuni belgilang — ketma-ket kunlar sanab boriladi",
        action: "Odat qo'shish",
        onAction: () => openHabitForm(context),
      );
    }
    final now = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 120),
      children: [
        for (final h in habits)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onLongPress: () => openHabitForm(context, habit: h),
              child: Column(children: [
                Row(children: [
                  Text(h.emoji, style: const TextStyle(fontSize: 24)),
                  Gap.s,
                  Expanded(child: Text(h.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.habit.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
                    child: Text('🔥 ${h.streak} kun', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.habit)),
                  ),
                ]),
                Gap.m,
                Row(children: [
                  for (final d in week)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => store.toggleHabit(h, d),
                        child: Column(children: [
                          Text(weekdaysShortUz[d.weekday - 1], style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: h.isDone(d) ? AppColors.habit : cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(11),
                              border: sameDay(d, now) ? Border.all(color: AppColors.habit, width: 1.5) : null,
                            ),
                            child: h.isDone(d)
                                ? const Icon(CupertinoIcons.checkmark, size: 18, color: Colors.white)
                                : Text('${d.day}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                          ),
                        ]),
                      ),
                    ),
                ]),
              ]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Tahrirlash uchun kartani bosib turing', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        ),
      ],
    );
  }
}
