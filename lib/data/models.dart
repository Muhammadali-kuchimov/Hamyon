import 'package:uuid/uuid.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
int? _i(dynamic v) => (v as num?)?.toInt();
String? _s(dynamic v) => v as String?;

/// Har bir yozuv `records` jadvalida JSON sifatida saqlanadi va shu shaklda sinxronlanadi.
abstract class Entity {
  String get id;
  String get kind;
  Map<String, dynamic> toMap();
}

// ───────────────────────── Moliya ─────────────────────────

enum TxnType { expense, income }

class Txn implements Entity {
  @override
  final String id;
  TxnType type;
  double amount;
  String currency;
  String categoryId;
  String note;
  int date; // ms
  String source; // manual | voice | photo | text | stock
  String accountId; // qaysi hisobdan/hisobga ('' bo'lsa — asosiy hisob)

  Txn({
    String? id,
    required this.type,
    required this.amount,
    this.currency = 'UZS',
    required this.categoryId,
    this.note = '',
    int? date,
    this.source = 'manual',
    this.accountId = '',
  })  : id = id ?? newId(),
        date = date ?? DateTime.now().millisecondsSinceEpoch;

  @override
  String get kind => 'txn';
  bool get isIncome => type == TxnType.income;
  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(date);

  @override
  Map<String, dynamic> toMap() => {
        'type': type.name,
        'amount': amount,
        'currency': currency,
        'categoryId': categoryId,
        'note': note,
        'date': date,
        'source': source,
        if (accountId.isNotEmpty) 'accountId': accountId,
      };

  factory Txn.fromMap(String id, Map<String, dynamic> m) => Txn(
        id: id,
        type: m['type'] == 'income' ? TxnType.income : TxnType.expense,
        amount: _d(m['amount']),
        currency: _s(m['currency']) ?? 'UZS',
        categoryId: _s(m['categoryId']) ?? 'other',
        note: _s(m['note']) ?? '',
        date: _i(m['date']),
        source: _s(m['source']) ?? 'manual',
        accountId: _s(m['accountId']) ?? '',
      );
}

class TxnCategory implements Entity {
  @override
  final String id;
  String name;
  String emoji;
  TxnType type;
  int color;
  double monthlyLimit; // 0 = cheklovsiz

  TxnCategory({
    String? id,
    required this.name,
    required this.emoji,
    required this.type,
    required this.color,
    this.monthlyLimit = 0,
  }) : id = id ?? newId();

  @override
  String get kind => 'category';

  /// Ko'rsatiladigan rang: eski standart ranglar iOS tizim ranglariga almashtiriladi.
  int get tone => _legacyTones[color] ?? color;

  @override
  Map<String, dynamic> toMap() => {
        'name': name,
        'emoji': emoji,
        'type': type.name,
        'color': color,
        'monthlyLimit': monthlyLimit,
      };

  factory TxnCategory.fromMap(String id, Map<String, dynamic> m) => TxnCategory(
        id: id,
        name: _s(m['name']) ?? '',
        emoji: _s(m['emoji']) ?? '•',
        type: m['type'] == 'income' ? TxnType.income : TxnType.expense,
        color: _i(m['color']) ?? 0xFF94A3B8,
        monthlyLimit: _d(m['monthlyLimit']),
      );
}

/// Parser va AI qaytaradigan kalitlar bilan bir xil id'lar.
List<TxnCategory> defaultCategories() => [
      TxnCategory(id: 'food', name: 'Oziq-ovqat', emoji: '🍽️', type: TxnType.expense, color: 0xFFFF9500),
      TxnCategory(id: 'transport', name: 'Transport', emoji: '🚕', type: TxnType.expense, color: 0xFF007AFF),
      TxnCategory(id: 'home', name: 'Uy va kommunal', emoji: '🏠', type: TxnType.expense, color: 0xFF30B0C7),
      TxnCategory(id: 'phone', name: 'Aloqa', emoji: '📱', type: TxnType.expense, color: 0xFF5856D6),
      TxnCategory(id: 'shopping', name: 'Xaridlar', emoji: '🛍️', type: TxnType.expense, color: 0xFFFF2D55),
      TxnCategory(id: 'health', name: "Sog'liq", emoji: '💊', type: TxnType.expense, color: 0xFFFF3B30),
      TxnCategory(id: 'education', name: "Ta'lim", emoji: '📚', type: TxnType.expense, color: 0xFFAF52DE),
      TxnCategory(id: 'fun', name: 'Dam olish', emoji: '🎬', type: TxnType.expense, color: 0xFF5AC8FA),
      TxnCategory(id: 'credit', name: 'Kredit', emoji: '🏦', type: TxnType.expense, color: 0xFF636366),
      TxnCategory(id: 'other', name: 'Boshqa', emoji: '📦', type: TxnType.expense, color: 0xFF8E8E93),
      TxnCategory(id: 'salary', name: 'Oylik', emoji: '💼', type: TxnType.income, color: 0xFF34C759),
      TxnCategory(id: 'business', name: 'Savdo', emoji: '🏪', type: TxnType.income, color: 0xFF00C7BE),
      TxnCategory(id: 'gift', name: "Sovg'a / bonus", emoji: '🎁', type: TxnType.income, color: 0xFFFFB300),
      TxnCategory(id: 'other_income', name: 'Boshqa daromad', emoji: '💰', type: TxnType.income, color: 0xFF30D158),
    ];

// ───────────────────────── Hisoblar va o'tkazmalar ─────────────────────────

/// Pul turgan joy: naqd, plastik karta, bank hisobi, elektron hamyon.
class Account implements Entity {
  /// Eski yozuvlar (hisobi ko'rsatilmagan) shu hisobga tegishli deb hisoblanadi.
  static const cashId = 'cash';

  @override
  final String id;
  String name;
  String emoji;
  String currency;
  int color;
  double initialBalance;
  bool archived;
  int order;

  Account({
    String? id,
    required this.name,
    this.emoji = '💳',
    this.currency = 'UZS',
    this.color = 0xFF60A5FA,
    this.initialBalance = 0,
    this.archived = false,
    this.order = 0,
  }) : id = id ?? newId();

  @override
  String get kind => 'account';

  @override
  Map<String, dynamic> toMap() => {
        'name': name,
        'emoji': emoji,
        'currency': currency,
        'color': color,
        'initialBalance': initialBalance,
        'archived': archived,
        'order': order,
      };

  factory Account.fromMap(String id, Map<String, dynamic> m) => Account(
        id: id,
        name: _s(m['name']) ?? '',
        emoji: _s(m['emoji']) ?? '💳',
        currency: _s(m['currency']) ?? 'UZS',
        color: _i(m['color']) ?? 0xFF60A5FA,
        initialBalance: _d(m['initialBalance']),
        archived: m['archived'] == true,
        order: _i(m['order']) ?? 0,
      );
}

/// Tayyor hisob turlari: (emoji, nom, rang).
const accountPresets = <(String, String, int)>[
  ('💵', 'Naqd pul', 0xFF34D399),
  ('💳', 'Uzcard', 0xFF60A5FA),
  ('💳', 'Humo', 0xFFF59E0B),
  ('🌍', 'Visa / Mastercard', 0xFFA78BFA),
  ('🏦', 'Bank hisobi', 0xFF38BDF8),
  ('📱', 'Elektron hamyon', 0xFFF472B6),
  ('🐷', "Jamg'arma", 0xFFFACC15),
];

/// Bir hisobdan boshqasiga o'tkazma. Umumiy balansni o'zgartirmaydi;
/// komissiya bo'lsa, u alohida xarajat yozuvi sifatida saqlanadi (`feeTxnId`).
class Transfer implements Entity {
  @override
  final String id;
  String fromId;
  String toId;
  double amount; // fromId hisobi valyutasida yechiladi
  double toAmount; // toId hisobiga tushadigan summa (valyuta boshqa bo'lsa farq qiladi)
  double fee;
  String note;
  int date;
  String feeTxnId;

  Transfer({
    String? id,
    required this.fromId,
    required this.toId,
    required this.amount,
    double? toAmount,
    this.fee = 0,
    this.note = '',
    int? date,
    this.feeTxnId = '',
  })  : id = id ?? newId(),
        toAmount = toAmount ?? amount,
        date = date ?? DateTime.now().millisecondsSinceEpoch;

  @override
  String get kind => 'transfer';
  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(date);

  @override
  Map<String, dynamic> toMap() => {
        'fromId': fromId,
        'toId': toId,
        'amount': amount,
        'toAmount': toAmount,
        'fee': fee,
        'note': note,
        'date': date,
        'feeTxnId': feeTxnId,
      };

  factory Transfer.fromMap(String id, Map<String, dynamic> m) => Transfer(
        id: id,
        fromId: _s(m['fromId']) ?? Account.cashId,
        toId: _s(m['toId']) ?? Account.cashId,
        amount: _d(m['amount']),
        toAmount: m['toAmount'] == null ? null : _d(m['toAmount']),
        fee: _d(m['fee']),
        note: _s(m['note']) ?? '',
        date: _i(m['date']),
        feeTxnId: _s(m['feeTxnId']) ?? '',
      );
}

// ───────────────────────── Qarzlar ─────────────────────────

/// gave — men berdim (menga qaytarishadi); took — men oldim (men qaytaraman)
enum DebtDirection { gave, took }

class Debt implements Entity {
  @override
  final String id;
  String person;
  double amount;
  double paid;
  String currency;
  DebtDirection direction;
  String note;
  int date;
  int? dueDate;

  Debt({
    String? id,
    required this.person,
    required this.amount,
    this.paid = 0,
    this.currency = 'UZS',
    required this.direction,
    this.note = '',
    int? date,
    this.dueDate,
  })  : id = id ?? newId(),
        date = date ?? DateTime.now().millisecondsSinceEpoch;

  @override
  String get kind => 'debt';
  double get left => (amount - paid).clamp(0, double.infinity).toDouble();
  bool get closed => left <= 0.009;

  @override
  Map<String, dynamic> toMap() => {
        'person': person,
        'amount': amount,
        'paid': paid,
        'currency': currency,
        'direction': direction.name,
        'note': note,
        'date': date,
        'dueDate': dueDate,
      };

  factory Debt.fromMap(String id, Map<String, dynamic> m) => Debt(
        id: id,
        person: _s(m['person']) ?? '',
        amount: _d(m['amount']),
        paid: _d(m['paid']),
        currency: _s(m['currency']) ?? 'UZS',
        direction: m['direction'] == 'took' ? DebtDirection.took : DebtDirection.gave,
        note: _s(m['note']) ?? '',
        date: _i(m['date']),
        dueDate: _i(m['dueDate']),
      );
}

// ───────────────────────── Maqsadlar ─────────────────────────

class Goal implements Entity {
  @override
  final String id;
  String title;
  String emoji;
  double target;
  double saved;
  int? deadline;

  Goal({String? id, required this.title, this.emoji = '🎯', required this.target, this.saved = 0, this.deadline})
      : id = id ?? newId();

  @override
  String get kind => 'goal';
  double get progress => target <= 0 ? 0 : (saved / target).clamp(0, 1).toDouble();

  @override
  Map<String, dynamic> toMap() =>
      {'title': title, 'emoji': emoji, 'target': target, 'saved': saved, 'deadline': deadline};

  factory Goal.fromMap(String id, Map<String, dynamic> m) => Goal(
        id: id,
        title: _s(m['title']) ?? '',
        emoji: _s(m['emoji']) ?? '🎯',
        target: _d(m['target']),
        saved: _d(m['saved']),
        deadline: _i(m['deadline']),
      );
}

// ───────────────────────── Odatlar ─────────────────────────

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Habit implements Entity {
  @override
  final String id;
  String title;
  String emoji;
  List<String> doneDays;

  Habit({String? id, required this.title, this.emoji = '🔥', List<String>? doneDays})
      : id = id ?? newId(),
        doneDays = doneDays ?? [];

  @override
  String get kind => 'habit';

  bool isDone(DateTime d) => doneDays.contains(dayKey(d));

  /// Ketma-ket kunlar: bugun yoki kecha bajarilgan bo'lsa davom etadi.
  int get streak {
    final days = doneDays.toSet();
    var d = DateTime.now();
    if (!days.contains(dayKey(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(dayKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  @override
  Map<String, dynamic> toMap() => {'title': title, 'emoji': emoji, 'doneDays': doneDays};

  factory Habit.fromMap(String id, Map<String, dynamic> m) => Habit(
        id: id,
        title: _s(m['title']) ?? '',
        emoji: _s(m['emoji']) ?? '🔥',
        doneDays: ((m['doneDays'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

// ───────────────────────── Vazifalar ─────────────────────────

class TaskItem implements Entity {
  @override
  final String id;
  String title;
  bool done;
  int? dueAt;
  bool remind;
  double? amount;
  int createdAt;

  TaskItem({String? id, required this.title, this.done = false, this.dueAt, this.remind = true, this.amount, int? createdAt})
      : id = id ?? newId(),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  @override
  String get kind => 'task';
  DateTime? get due => dueAt == null ? null : DateTime.fromMillisecondsSinceEpoch(dueAt!);
  bool get overdue => !done && dueAt != null && dueAt! < DateTime.now().millisecondsSinceEpoch;

  @override
  Map<String, dynamic> toMap() =>
      {'title': title, 'done': done, 'dueAt': dueAt, 'remind': remind, 'amount': amount, 'createdAt': createdAt};

  factory TaskItem.fromMap(String id, Map<String, dynamic> m) => TaskItem(
        id: id,
        title: _s(m['title']) ?? '',
        done: m['done'] == true,
        dueAt: _i(m['dueAt']),
        remind: m['remind'] != false,
        amount: (m['amount'] as num?)?.toDouble(),
        createdAt: _i(m['createdAt']),
      );
}

// ───────────────────────── Ombor ─────────────────────────

class Product implements Entity {
  @override
  final String id;
  String name;
  String unit;
  double qty;
  double buyPrice;
  double sellPrice;
  double minQty;

  Product({
    String? id,
    required this.name,
    this.unit = 'dona',
    this.qty = 0,
    this.buyPrice = 0,
    this.sellPrice = 0,
    this.minQty = 0,
  }) : id = id ?? newId();

  @override
  String get kind => 'product';
  bool get low => minQty > 0 && qty <= minQty;

  @override
  Map<String, dynamic> toMap() => {
        'name': name,
        'unit': unit,
        'qty': qty,
        'buyPrice': buyPrice,
        'sellPrice': sellPrice,
        'minQty': minQty,
      };

  factory Product.fromMap(String id, Map<String, dynamic> m) => Product(
        id: id,
        name: _s(m['name']) ?? '',
        unit: _s(m['unit']) ?? 'dona',
        qty: _d(m['qty']),
        buyPrice: _d(m['buyPrice']),
        sellPrice: _d(m['sellPrice']),
        minQty: _d(m['minQty']),
      );
}

/// in — kirim, sale — naqd sotuv, credit — nasiya sotuv
enum StockKind { inbound, sale, credit }

class StockMove implements Entity {
  @override
  final String id;
  String productId;
  StockKind type;
  double qty;
  double price; // birlik narxi
  String customer;
  int date;

  StockMove({
    String? id,
    required this.productId,
    required this.type,
    required this.qty,
    required this.price,
    this.customer = '',
    int? date,
  })  : id = id ?? newId(),
        date = date ?? DateTime.now().millisecondsSinceEpoch;

  @override
  String get kind => 'stock';
  double get total => qty * price;

  @override
  Map<String, dynamic> toMap() =>
      {'productId': productId, 'type': type.name, 'qty': qty, 'price': price, 'customer': customer, 'date': date};

  factory StockMove.fromMap(String id, Map<String, dynamic> m) => StockMove(
        id: id,
        productId: _s(m['productId']) ?? '',
        type: StockKind.values.firstWhere((k) => k.name == m['type'], orElse: () => StockKind.inbound),
        qty: _d(m['qty']),
        price: _d(m['price']),
        customer: _s(m['customer']) ?? '',
        date: _i(m['date']),
      );
}

// ───────────────────────── Taqvim ─────────────────────────

enum EventKind { event, meeting, birthday }

class CalEvent implements Entity {
  @override
  final String id;
  String title;
  int date;
  EventKind type;
  bool yearly;
  bool remind;

  CalEvent({String? id, required this.title, required this.date, this.type = EventKind.event, this.yearly = false, this.remind = true})
      : id = id ?? newId();

  @override
  String get kind => 'event';
  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(date);

  bool occursOn(DateTime d) {
    final e = dateTime;
    if (yearly) return e.month == d.month && e.day == d.day;
    return e.year == d.year && e.month == d.month && e.day == d.day;
  }

  @override
  Map<String, dynamic> toMap() => {'title': title, 'date': date, 'type': type.name, 'yearly': yearly, 'remind': remind};

  factory CalEvent.fromMap(String id, Map<String, dynamic> m) => CalEvent(
        id: id,
        title: _s(m['title']) ?? '',
        date: _i(m['date']) ?? 0,
        type: EventKind.values.firstWhere((k) => k.name == m['type'], orElse: () => EventKind.event),
        yearly: m['yearly'] == true,
        remind: m['remind'] != false,
      );
}

/// Avvalgi versiyadagi standart toifa ranglari → iOS tizim ranglari.
const Map<int, int> _legacyTones = {
  0xFFF97316: 0xFFFF9500,
  0xFFFACC15: 0xFF007AFF,
  0xFF38BDF8: 0xFF30B0C7,
  0xFFA78BFA: 0xFF5856D6,
  0xFFF472B6: 0xFFFF2D55,
  0xFF34D399: 0xFFFF3B30,
  0xFF60A5FA: 0xFFAF52DE,
  0xFFE879F9: 0xFF5AC8FA,
  0xFFF87171: 0xFF636366,
  0xFF94A3B8: 0xFF8E8E93,
  0xFF22C55E: 0xFF34C759,
  0xFF14B8A6: 0xFF00C7BE,
  0xFFEAB308: 0xFFFFB300,
  0xFF84CC16: 0xFF30D158,
};
