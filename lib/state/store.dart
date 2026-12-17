import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../data/subscription.dart';
import '../services/notifications.dart';

/// Ilovaning yagona holat manbai: lokal bazani xotirada ushlaydi, o'zgarishlarni yozadi
/// va (server sozlangan bo'lsa) fon rejimida sinxronlaydi.
class Store extends ChangeNotifier {
  final LocalDb _db = LocalDb();
  late SharedPreferences _prefs;
  final Map<String, Map<String, Map<String, dynamic>>> _data = {};
  bool ready = false;

  // ───────────── Sozlamalar ─────────────
  String get name => _prefs.getString('name') ?? '';
  set name(String v) => _setStr('name', v.trim());

  String get currency => _prefs.getString('currency') ?? 'UZS';
  set currency(String v) => _setStr('currency', v);

  ThemeMode get themeMode =>
      ThemeMode.values[_prefs.getInt('theme') ?? ThemeMode.system.index];
  set themeMode(ThemeMode m) {
    _prefs.setInt('theme', m.index);
    notifyListeners();
  }

  bool get hideBalance => _prefs.getBool('hideBalance') ?? false;
  set hideBalance(bool v) {
    _prefs.setBool('hideBalance', v);
    notifyListeners();
  }

  bool get onboarded => _prefs.getBool('onboarded') ?? false;
  set onboarded(bool v) {
    _prefs.setBool('onboarded', v);
    notifyListeners();
  }

  String get serverUrl => _prefs.getString('serverUrl') ?? '';
  set serverUrl(String v) {
    var u = v.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    _setStr('serverUrl', u);
    if (u.isNotEmpty) _scheduleSync(immediate: true);
  }

  String get syncKey => _prefs.getString('syncKey')!;
  set syncKey(String v) {
    _prefs.setString('syncKey', v.trim());
    _prefs.setInt('cursor', 0); // yangi kalit — hammasini qaytadan olamiz
    notifyListeners();
    _markAllDirty().then((_) => _scheduleSync(immediate: true));
  }

  /// 1 birlik valyuta necha so'm (taxminiy, foydalanuvchi o'zgartiradi).
  Map<String, double> get rates {
    final raw = _prefs.getString('rates');
    final def = {
      'UZS': 1.0,
      'USD': 12000.0,
      'EUR': 14000.0,
      'RUB': 150.0,
      'KZT': 25.0
    };
    if (raw == null) return def;
    final m = (jsonDecode(raw) as Map)
        .map((k, v) => MapEntry(k as String, (v as num).toDouble()));
    return {...def, ...m};
  }

  void setRate(String cur, double v) {
    final r = rates..[cur] = v;
    _prefs.setString('rates', jsonEncode(r));
    notifyListeners();
  }

  void _setStr(String k, String v) {
    _prefs.setString(k, v);
    notifyListeners();
  }

  // ───────────── Ishga tushirish ─────────────
  // PREMIUM OBUNA TIZIMI

  Subscription get subscription {
    final raw = _prefs.getString('subscription');
    if (raw == null) return const Subscription();

    try {
      return Subscription.fromMap(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      return const Subscription();
    }
  }

  bool get isPremium => subscription.isPremium;

  bool get isTrialActive => subscription.isTrialActive;

  int get subscriptionDaysRemaining => subscription.daysRemaining;

  /// Store (Play/App Store) orqali tasdiqlangan premium muddatini saqlash.
  Future<void> activatePremium(DateTime expiresAt) async {
    final premium = Subscription(
      plan: SubscriptionPlan.premium,
      expiresAt: expiresAt,
    );
    await _prefs.setString('subscription', jsonEncode(premium.toMap()));
    notifyListeners();
  }

  Future<bool> startFreeTrial({int days = 7}) async {
    if (_prefs.getBool('trialUsed') ?? false) {
      return false;
    }

    final trial = Subscription(
      trialEndsAt: DateTime.now().add(Duration(days: days)),
    );

    await _prefs.setString(
      'subscription',
      jsonEncode(trial.toMap()),
    );

    await _prefs.setBool('trialUsed', true);

    notifyListeners();
    return true;
  }

  // Serverdagi tasdiqlangan obunani lokal Premium huquqiga sinxronlaydi.
  Future<void> refreshSubscription() async {
    if (serverUrl.isNotEmpty) {
      try {
        final response = await http.get(
          Uri.parse('$serverUrl/billing/me'),
          headers: {'authorization': 'Bearer $syncKey'},
        ).timeout(const Duration(seconds: 12));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          if (data['active'] == true && data['expiresAt'] is num) {
            final expiry = DateTime.fromMillisecondsSinceEpoch((data['expiresAt'] as num).toInt());
            final verified = Subscription(plan: SubscriptionPlan.premium, expiresAt: expiry);
            await _prefs.setString('subscription', jsonEncode(verified.toMap()));
          } else if (!subscription.isTrialActive) {
            await _prefs.remove('subscription');
          }
          notifyListeners();
          return;
        }
      } catch (_) {
        // Internet bo'lmasa, avvalgi lokal obuna holati saqlanadi.
      }
    }

    final current = subscription;
    if (!current.isPremium && _prefs.getString('subscription') != null) {
      await _prefs.remove('subscription');
    }
    notifyListeners();
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    if (_prefs.getString('syncKey') == null) {
      final r = Random.secure();
      final bytes = List<int>.generate(32, (_) => r.nextInt(256));
      await _prefs.setString(
          'syncKey', base64UrlEncode(bytes).replaceAll('=', ''));
    }
    await _db.open();
    for (final row in await _db.all()) {
      _data.putIfAbsent(row.kind, () => {})[row.id] = row.data;
    }
    if ((_data['category'] ?? {}).isEmpty) {
      for (final c in defaultCategories()) {
        await save(c, notify: false);
      }
    }
    await _ensureCashAccount();
    ready = true;
    notifyListeners();
    _scheduleSync(immediate: true);
    unawaited(refreshSubscription());
  }

  // ───────────── Yozish ─────────────
  Future<void> save(Entity e, {bool notify = true}) async {
    final data = e.toMap();
    final now = DateTime.now().millisecondsSinceEpoch;
    _data.putIfAbsent(e.kind, () => {})[e.id] = data;
    await _db.put(e.kind, e.id, data, now);
    _afterChange(e);
    if (notify) notifyListeners();
    _scheduleSync();
  }

  Future<void> remove(Entity e) async {
    _data[e.kind]?.remove(e.id);
    await _db.put(e.kind, e.id, const {}, DateTime.now().millisecondsSinceEpoch,
        deleted: true);
    await Notifier.instance.cancel(e.id);
    notifyListeners();
    _scheduleSync();
  }

  void _afterChange(Entity e) {
    if (e is TaskItem) Notifier.instance.syncTask(e);
    if (e is CalEvent) Notifier.instance.syncEvent(e);
    if (e is Debt) Notifier.instance.syncDebt(e);
  }

  // ───────────── O'qish ─────────────
  List<T> _list<T>(String kind, T Function(String, Map<String, dynamic>) f) =>
      (_data[kind] ?? const {}).entries.map((e) => f(e.key, e.value)).toList();

  List<Txn> get txns =>
      _list('txn', Txn.fromMap)..sort((a, b) => b.date.compareTo(a.date));
  List<TxnCategory> get categories => _list('category', TxnCategory.fromMap);
  List<Debt> get debts =>
      _list('debt', Debt.fromMap)..sort((a, b) => b.date.compareTo(a.date));
  List<Goal> get goals => _list('goal', Goal.fromMap);
  List<Habit> get habits => _list('habit', Habit.fromMap);
  List<TaskItem> get tasks => _list('task', TaskItem.fromMap)
    ..sort((a, b) {
      if (a.done != b.done) return a.done ? 1 : -1;
      return (a.dueAt ?? 1 << 52).compareTo(b.dueAt ?? 1 << 52);
    });
  List<Product> get products => _list('product', Product.fromMap)
    ..sort((a, b) => a.name.compareTo(b.name));
  List<StockMove> get stockMoves => _list('stock', StockMove.fromMap)
    ..sort((a, b) => b.date.compareTo(a.date));
  List<CalEvent> get events => _list('event', CalEvent.fromMap);
  List<Account> get accounts => _list('account', Account.fromMap)
    ..sort((a, b) => a.order != b.order ? a.order.compareTo(b.order) : a.name.compareTo(b.name));
  List<Account> get activeAccounts => accounts.where((a) => !a.archived).toList();
  List<Transfer> get transfers =>
      _list('transfer', Transfer.fromMap)..sort((a, b) => b.date.compareTo(a.date));

  /// Hisob topilmasa (masalan, o'chirilgan) — asosiy naqd hisob.
  Account accountOf(String id) {
    final key = _resolveAcc(id);
    final m = _data['account']?[key];
    if (m != null) return Account.fromMap(key, m);
    return Account(id: Account.cashId, name: 'Naqd pul', emoji: '💵', currency: currency, color: 0xFF34D399);
  }

  /// Yozuv qaysi hisobga tegishli (eski yozuvlar — naqd hisobga).
  String accountIdOf(Txn t) => _resolveAcc(t.accountId);

  /// Yangi yozuv uchun oxirgi tanlangan hisob.
  String get lastAccountId {
    final id = _prefs.getString('lastAccount') ?? Account.cashId;
    final m = _data['account']?[id];
    if (m == null || m['archived'] == true) return Account.cashId;
    return id;
  }

  set lastAccountId(String id) => _prefs.setString('lastAccount', id);

  Future<void> _ensureCashAccount() async {
    if (_data['account']?[Account.cashId] != null) return;
    await save(
        Account(id: Account.cashId, name: 'Naqd pul', emoji: '💵', currency: currency, color: 0xFF34D399),
        notify: false);
  }

  TxnCategory categoryOf(String id) {
    final m = _data['category']?[id];
    if (m != null) return TxnCategory.fromMap(id, m);
    return TxnCategory(
        id: id,
        name: 'Boshqa',
        emoji: '📦',
        type: TxnType.expense,
        color: 0xFF94A3B8);
  }

  List<TxnCategory> categoriesOf(TxnType t) =>
      categories.where((c) => c.type == t).toList();

  // ───────────── Hisob-kitob ─────────────
  double toMain(double amount, String cur) => convert(amount, cur, currency);

  /// Bir valyutadan boshqasiga (sozlamalardagi kurs bo'yicha).
  double convert(double amount, String from, String to) {
    if (from == to) return amount;
    final r = rates;
    return amount * (r[from] ?? 1) / (r[to] ?? 1);
  }

  /// Hisob qoldig'i — hisobning o'z valyutasida.
  double accountBalance(Account a) {
    var b = a.initialBalance;
    for (final t in txns) {
      if (accountIdOf(t) != a.id) continue;
      final v = convert(t.amount, t.currency, a.currency);
      b += t.isIncome ? v : -v;
    }
    for (final tr in transfers) {
      if (_resolveAcc(tr.fromId) == a.id) b -= tr.amount;
      if (_resolveAcc(tr.toId) == a.id) b += tr.toAmount;
    }
    return b;
  }

  String _resolveAcc(String id) =>
      id.isEmpty || _data['account']?[id] == null ? Account.cashId : id;

  /// Barcha hisoblardagi pul — asosiy valyutada.
  double get totalBalance =>
      accounts.fold(0.0, (s, a) => s + toMain(accountBalance(a), a.currency));

  bool _inMonth(int ms, DateTime month) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return d.year == month.year && d.month == month.month;
  }

  List<Txn> txnsOfMonth(DateTime month) =>
      txns.where((t) => _inMonth(t.date, month)).toList();

  double sumOf(Iterable<Txn> list, TxnType type) => list
      .where((t) => t.type == type)
      .fold(0.0, (s, t) => s + toMain(t.amount, t.currency));

  double get balance =>
      sumOf(txns, TxnType.income) - sumOf(txns, TxnType.expense);

  double get owedToMe => debts
      .where((d) => d.direction == DebtDirection.gave && !d.closed)
      .fold(0.0, (s, d) => s + toMain(d.left, d.currency));

  double get iOwe => debts
      .where((d) => d.direction == DebtDirection.took && !d.closed)
      .fold(0.0, (s, d) => s + toMain(d.left, d.currency));

  Map<String, double> spentByCategory(DateTime month,
      {TxnType type = TxnType.expense}) {
    final m = <String, double>{};
    for (final t in txnsOfMonth(month).where((t) => t.type == type)) {
      m[t.categoryId] = (m[t.categoryId] ?? 0) + toMain(t.amount, t.currency);
    }
    return m;
  }

  // ───────────── O'tkazmalar ─────────────
  /// O'tkazmani saqlaydi. Komissiya bo'lsa, uni yuboruvchi hisobdan xarajat sifatida yozadi.
  Future<void> saveTransfer(Transfer tr) async {
    final from = accountOf(tr.fromId);
    final to = accountOf(tr.toId);
    if (tr.fee > 0) {
      final fee = Txn(
        id: tr.feeTxnId.isEmpty ? null : tr.feeTxnId,
        type: TxnType.expense,
        amount: tr.fee,
        currency: from.currency,
        categoryId: 'other',
        note: "O'tkazma komissiyasi: ${from.name} → ${to.name}",
        date: tr.date,
        source: 'transfer',
        accountId: from.id,
      );
      tr.feeTxnId = fee.id;
      await save(fee, notify: false);
    } else if (tr.feeTxnId.isNotEmpty) {
      final m = _data['txn']?[tr.feeTxnId];
      if (m != null) await remove(Txn.fromMap(tr.feeTxnId, m));
      tr.feeTxnId = '';
    }
    await save(tr);
  }

  Future<void> removeTransfer(Transfer tr) async {
    if (tr.feeTxnId.isNotEmpty) {
      final m = _data['txn']?[tr.feeTxnId];
      if (m != null) await remove(Txn.fromMap(tr.feeTxnId, m));
    }
    await remove(tr);
  }

  /// Komissiya yozuvi qaysi o'tkazmaga tegishli.
  Transfer? transferOf(String txnId) {
    for (final tr in transfers) {
      if (tr.feeTxnId == txnId) return tr;
    }
    return null;
  }

  /// Hisobda yozuv yoki o'tkazma bormi (bo'lsa — o'chirish o'rniga arxivlanadi).
  bool accountInUse(Account a) =>
      txns.any((t) => accountIdOf(t) == a.id) ||
      transfers.any((t) => _resolveAcc(t.fromId) == a.id || _resolveAcc(t.toId) == a.id);

  // ───────────── Domen amallari ─────────────
  Future<void> repayDebt(Debt d, double amount) async {
    d.paid = (d.paid + amount).clamp(0, d.amount).toDouble();
    await save(d);
  }

  Future<void> toggleHabit(Habit h, DateTime day) async {
    final k = dayKey(day);
    if (h.doneDays.contains(k)) {
      h.doneDays.remove(k);
    } else {
      h.doneDays.add(k);
    }
    await save(h);
  }

  /// Ombor harakati: qoldiqni yangilaydi va pul tomonini avtomatik yozadi.
  Future<void> addStockMove(StockMove mv, {bool recordMoney = true}) async {
    final pm = _data['product']?[mv.productId];
    if (pm == null) return;
    final p = Product.fromMap(mv.productId, pm);
    p.qty += mv.type == StockKind.inbound ? mv.qty : -mv.qty;
    await save(p, notify: false);
    await save(mv, notify: false);
    if (recordMoney && mv.total > 0) {
      switch (mv.type) {
        case StockKind.inbound:
          await save(
              Txn(
                  type: TxnType.expense,
                  amount: mv.total,
                  currency: currency,
                  categoryId: 'other',
                  note: 'Kirim: ${p.name} × ${_q(mv.qty)}',
                  date: mv.date,
                  source: 'stock'),
              notify: false);
        case StockKind.sale:
          await save(
              Txn(
                  type: TxnType.income,
                  amount: mv.total,
                  currency: currency,
                  categoryId: 'business',
                  note: 'Sotuv: ${p.name} × ${_q(mv.qty)}',
                  date: mv.date,
                  source: 'stock'),
              notify: false);
        case StockKind.credit:
          await save(
              Debt(
                  person: mv.customer.isEmpty ? 'Mijoz' : mv.customer,
                  amount: mv.total,
                  currency: currency,
                  direction: DebtDirection.gave,
                  note: 'Nasiya: ${p.name} × ${_q(mv.qty)}',
                  date: mv.date),
              notify: false);
      }
    }
    notifyListeners();
  }

  String _q(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  // ───────────── Zaxira nusxa ─────────────
  String exportJson() => jsonEncode({'app': 'hamyon', 'v': 1, 'data': _data});

  Future<int> importJson(String raw) async {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final data = (j['data'] as Map).cast<String, dynamic>();
    var n = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final kind in data.keys) {
      final rows = (data[kind] as Map).cast<String, dynamic>();
      for (final e in rows.entries) {
        final m = (e.value as Map).cast<String, dynamic>();
        _data.putIfAbsent(kind, () => {})[e.key] = m;
        await _db.put(kind, e.key, m, now);
        n++;
      }
    }
    notifyListeners();
    _scheduleSync();
    return n;
  }

  // ───────────── Sinxronlash ─────────────
  Timer? _syncTimer;
  bool syncing = false;
  String? syncError;
  int get cursor => _prefs.getInt('cursor') ?? 0;
  DateTime? get lastSync {
    final v = _prefs.getInt('lastSync');
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  void _scheduleSync({bool immediate = false}) {
    if (serverUrl.isEmpty) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(Duration(seconds: immediate ? 0 : 3), () => syncNow());
  }

  Future<void> _markAllDirty() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final kind in _data.keys) {
      for (final e in _data[kind]!.entries) {
        await _db.put(kind, e.key, e.value, now);
      }
    }
  }

  Map<String, String> get _headers =>
      {'authorization': 'Bearer $syncKey', 'content-type': 'application/json'};

  Future<bool> syncNow() async {
    if (serverUrl.isEmpty || syncing) return false;
    syncing = true;
    syncError = null;
    notifyListeners();
    try {
      final dirty = await _db.dirty();
      final res = await http
          .post(Uri.parse('$serverUrl/sync'),
              headers: _headers,
              body: jsonEncode({
                'since': cursor,
                'changes': dirty.map((r) => r.toSyncJson()).toList()
              }))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200)
        throw Exception('Server javobi: ${res.statusCode}');
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      await _db.markClean(dirty);
      for (final c in (j['changes'] as List? ?? const [])) {
        await _applyRemote((c as Map).cast<String, dynamic>());
      }
      await _prefs.setInt('cursor', (j['cursor'] as num?)?.toInt() ?? cursor);
      await _prefs.setInt('lastSync', DateTime.now().millisecondsSinceEpoch);
      return true;
    } catch (e) {
      syncError = e is TimeoutException
          ? 'Server javob bermadi'
          : e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> _applyRemote(Map<String, dynamic> c) async {
    final kind = c['kind'] as String;
    final id = c['id'] as String;
    final updated = (c['updated_at'] as num).toInt();
    final deleted = c['deleted'] == true || c['deleted'] == 1;
    final local = await _db.updatedAtOf(kind, id);
    if (local != null && local > updated) return; // lokal versiya yangiroq
    final data = ((c['data'] as Map?) ?? const {}).cast<String, dynamic>();
    await _db.put(kind, id, data, updated, deleted: deleted, dirty: false);
    if (deleted) {
      _data[kind]?.remove(id);
      await Notifier.instance.cancel(id);
    } else {
      _data.putIfAbsent(kind, () => {})[id] = data;
      switch (kind) {
        case 'task':
          _afterChange(TaskItem.fromMap(id, data));
        case 'event':
          _afterChange(CalEvent.fromMap(id, data));
        case 'debt':
          _afterChange(Debt.fromMap(id, data));
      }
    }
  }

  // ───────────── AI: chek surati ─────────────
  /// Server sozlangan va unda AI kaliti bo'lsa, chekni o'qiydi.
  Future<Map<String, dynamic>> readReceipt(List<int> bytes, String mime) async {
    if (serverUrl.isEmpty) {
      throw Exception(
          "Chekni o'qish uchun Sozlamalar → Server manzilini kiriting");
    }
    final res = await http
        .post(Uri.parse('$serverUrl/ai/receipt'),
            headers: _headers,
            body:
                jsonEncode({'imageBase64': base64Encode(bytes), 'mime': mime}))
        .timeout(const Duration(seconds: 60));
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 501)
      throw Exception('Serverda AI yoqilmagan (ANTHROPIC_API_KEY)');
    if (res.statusCode != 200)
      throw Exception("Chekni o'qib bo'lmadi (${res.statusCode})");
    return j;
  }

  Future<void> wipeAll() async {
    await _db.wipe();
    _data.clear();
    for (final c in defaultCategories()) {
      await save(c, notify: false);
    }
    await _ensureCashAccount();
    notifyListeners();
  }
}
