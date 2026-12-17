import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../ai/parser.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../widgets/common.dart';
import 'accounts.dart';
import 'forms.dart';
import 'inventory.dart';

/// Qo'shish oynasidan qaytadigan natija — oyna yopilgach, tegishli forma ochiladi.
class AddAction {
  final ParseResult? parsed;
  final String source;
  final String? manual; // expense | income | transfer | debt | task | event | stock
  final Map<String, dynamic>? receipt;
  const AddAction({this.parsed, this.source = 'text', this.manual, this.receipt});
}

Future<void> showAddSheet(BuildContext context) async {
  final a = await showModalBottomSheet<AddAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: const _AddSheet(),
    ),
  );
  if (a == null || !context.mounted) return;
  await handleAddAction(context, a);
}

Future<void> handleAddAction(BuildContext context, AddAction a) async {
  final store = context.read<Store>();
  if (a.manual != null) {
    switch (a.manual) {
      case 'expense':
        return openTxnForm(context);
      case 'income':
        return openTxnForm(context, type: TxnType.income);
      case 'transfer':
        return openTransferForm(context);
      case 'debt':
        return openDebtForm(context);
      case 'task':
        return openTaskForm(context);
      case 'event':
        return openEventForm(context);
      case 'stock':
        push(context, const InventoryScreen());
        return;
    }
    return;
  }

  final rc = a.receipt;
  if (rc != null) {
    final total = (rc['total'] as num?)?.toDouble();
    if (total == null || total <= 0) {
      toast(context, "Chekdan summani topib bo'lmadi");
      return;
    }
    int? date;
    final ds = rc['date'] as String?;
    if (ds != null) date = DateTime.tryParse(ds)?.millisecondsSinceEpoch;
    final cat = rc['category'] as String?;
    return openTxnForm(
      context,
      amount: total,
      currency: rc['currency'] as String?,
      category: store.categories.any((c) => c.id == cat) ? cat : 'other',
      note: (rc['merchant'] as String?) ?? 'Chek',
      date: date,
      source: 'photo',
    );
  }

  final r = a.parsed;
  if (r == null) return;
  switch (r.kind) {
    case ParsedKind.expense:
    case ParsedKind.income:
      if (r.guessed) toast(context, "Summani tekshiring: ${r.amount?.toStringAsFixed(0)} deb tushundim");
      return openTxnForm(
        context,
        type: r.kind == ParsedKind.income ? TxnType.income : TxnType.expense,
        amount: r.amount,
        category: r.category,
        currency: r.currency,
        note: r.note,
        source: a.source,
      );
    case ParsedKind.debt:
      if (r.repay && r.person != null) {
        final dir = r.tookDebt ? DebtDirection.took : DebtDirection.gave;
        for (final d in store.debts) {
          if (!d.closed && d.direction == dir && d.person.toLowerCase() == r.person!.toLowerCase()) {
            return openRepay(context, d, amount: r.amount);
          }
        }
        toast(context, '${r.person} bilan ochiq qarz topilmadi — yangi qarz sifatida yozamiz');
      }
      return openDebtForm(context, person: r.person, amount: r.amount, took: r.tookDebt, note: r.note, dueDate: r.dueAt);
    case ParsedKind.task:
      return openTaskForm(context, title: r.title, dueAt: r.dueAt, amount: r.amount);
    case ParsedKind.unknown:
      toast(context, 'Tushunmadim. Masalan: «Kofe 25 ming» yoki «Ertaga soat 9 da dorixonaga borish»');
  }
}

class _AddSheet extends StatefulWidget {
  const _AddSheet();

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final _text = TextEditingController();
  final _stt = SpeechToText();
  bool _listening = false;
  bool _finished = false;
  bool _busy = false;
  bool _speechInitialized = false;
  bool _speechAvailable = false;
  bool _finalReceived = false;
  bool _starting = false;
  String? _speechLocale;
  String _words = '';

  @override
  void dispose() {
    _stt.cancel();
    _text.dispose();
    super.dispose();
  }

  void _submitText(String s, String source) {
    if (_finished || s.trim().isEmpty) return;
    _finished = true;
    Navigator.pop(context, AddAction(parsed: parseText(s), source: source));
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _stt.stop();
      return;
    }
    final ok = await _stt.initialize(
      onStatus: (s) {
        if (!mounted) return;
        if (s == 'done' || s == 'notListening') {
          setState(() => _listening = false);
          if (_words.isNotEmpty) _submitText(_words, 'voice');
        }
      },
      onError: (e) {
        if (!mounted) return;
        setState(() => _listening = false);
        if (e.errorMsg != 'error_no_match') toast(context, 'Ovozni tanib bo\'lmadi, qayta urinib ko\'ring');
      },
    );
    if (!ok) {
      if (mounted) toast(context, 'Mikrofon yoki nutqni aniqlash ruxsati berilmagan');
      return;
    }
    String? locale;
    final locales = await _stt.locales();
    for (final pref in ['uz', 'ru']) {
      for (final l in locales) {
        if (l.localeId.toLowerCase().startsWith(pref)) {
          locale = l.localeId;
          break;
        }
      }
      if (locale != null) break;
    }
    if (!mounted) return;
    setState(() {
      _listening = true;
      _words = '';
    });
    await _stt.listen(
      onResult: (r) {
        if (!mounted) return;
        setState(() => _words = r.recognizedWords);
        if (r.finalResult && _words.isNotEmpty) _submitText(_words, 'voice');
      },
      localeId: locale,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
    );
  }

  Future<void> _photo(ImageSource src) async {
    final store = context.read<Store>();
    final x = await ImagePicker().pickImage(source: src, maxWidth: 1600, imageQuality: 75);
    if (x == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await x.readAsBytes();
      final data = await store.readReceipt(bytes, x.mimeType ?? 'image/jpeg');
      if (mounted) Navigator.pop(context, AddAction(receipt: data, source: 'photo'));
    } catch (e) {
      if (mounted) toast(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final manual = [
      ('expense', 'Xarajat', CupertinoIcons.arrow_up_right, AppColors.expense),
      ('income', 'Daromad', CupertinoIcons.arrow_down_left, AppColors.income),
      ('transfer', "O'tkazma", CupertinoIcons.arrow_right_arrow_left_circle, AppColors.goal),
      ('debt', 'Qarz', CupertinoIcons.arrow_right_arrow_left, AppColors.debt),
      ('task', 'Vazifa', CupertinoIcons.alarm, AppColors.task),
      ('event', 'Tadbir', CupertinoIcons.calendar, AppColors.goal),
      ('stock', 'Ombor', CupertinoIcons.cube_box_fill, AppColors.stock),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text("Nima qo'shamiz?", style: Theme.of(context).textTheme.titleLarge),
          Gap.m,
          // Mikrofon
          Center(
            child: GestureDetector(
              onTap: _toggleMic,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: _listening ? 132 : 112,
                height: _listening ? 132 : 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _listening ? AppColors.expense : cs.primary,
                  boxShadow: [
                    BoxShadow(
                      color: (_listening ? AppColors.expense : cs.primary).withValues(alpha: 0.35),
                      blurRadius: _listening ? 40 : 24,
                      spreadRadius: _listening ? 6 : 0,
                    ),
                  ],
                ),
                child: Icon(_listening ? CupertinoIcons.stop_fill : CupertinoIcons.mic_fill, size: 48, color: AppColors.onAccent),
              ),
            ),
          ),
          Gap.s,
          Text(
            _listening
                ? (_words.isEmpty ? 'Eshityapman…' : '«$_words»')
                : (_speechLocale == null && _speechInitialized
                    ? "O'zbek tili topilmadi — qurilma standart tilidan foydalaniladi"
                    : 'Bosing va gapiring'),
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600, color: _listening ? cs.onSurface : cs.onSurfaceVariant),
          ),
          Gap.m,
          TextField(
            controller: _text,
            textInputAction: TextInputAction.send,
            onSubmitted: (s) => _submitText(s, 'text'),
            decoration: InputDecoration(
              hintText: 'Yoki yozing: «Benzin 200 ming»',
              suffixIcon: IconButton(icon: const Icon(CupertinoIcons.arrow_up), onPressed: () => _submitText(_text.text, 'text')),
            ),
          ),
          Gap.s,
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _photo(ImageSource.camera),
                icon: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(CupertinoIcons.camera),
                label: Text(_busy ? "O'qilmoqda…" : 'Chek surati'),
              ),
            ),
            Gap.s,
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _photo(ImageSource.gallery),
                icon: const Icon(CupertinoIcons.photo_on_rectangle),
                label: const Text('Galereya'),
              ),
            ),
          ]),
          const SectionTitle("Qo'lda kiritish"),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.1,
            children: [
              for (final m in manual)
                AppCard(
                  padding: const EdgeInsets.all(10),
                  onTap: () => Navigator.pop(context, AddAction(manual: m.$1)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconTile(icon: m.$3, color: m.$4, size: 38),
                      Gap.xs,
                      Text(m.$2, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    ],
                  ),
                ),
            ],
          ),
          Gap.m,
          Glass(
            padding: const EdgeInsets.all(14),
            radius: BorderRadius.circular(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SHUNDAY AYTING', style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.4)),
                Gap.xs,
                for (final ex in const [
                  (CupertinoIcons.cart_fill, Color(0xFFFF9500), '«Kofe 25 ming»'),
                  (CupertinoIcons.car_fill, Color(0xFF007AFF), '«Benzin 200 ming»'),
                  (CupertinoIcons.gift_fill, Color(0xFF34C759), '«Bonus 2 million oldim»'),
                  (CupertinoIcons.person_2_fill, Color(0xFFFF9500), '«Sardordan 1 million qarz oldim»'),
                  (CupertinoIcons.alarm_fill, Color(0xFF5856D6), '«Ertaga soat 9 da dorixonaga borish»'),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      IconTile(icon: ex.$1, color: ex.$2, size: 26),
                      const SizedBox(width: 10),
                      Expanded(child: Text(ex.$3, style: const TextStyle(fontSize: 15))),
                    ]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
