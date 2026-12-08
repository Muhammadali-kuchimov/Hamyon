const currencies = ['UZS', 'USD', 'EUR', 'RUB', 'KZT'];

const _symbols = {'UZS': "so'm", 'USD': r'$', 'EUR': '€', 'RUB': '₽', 'KZT': '₸'};

String currencySymbol(String c) => _symbols[c] ?? c;

String _group(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(' ');
    b.write(digits[i]);
  }
  return b.toString();
}

/// 1250000 → "1 250 000"; kasr faqat kerak bo'lsa.
String fmtNum(double v, {int decimals = 0}) {
  final neg = v < 0;
  final abs = v.abs();
  final whole = abs.truncate();
  var s = _group(whole.toString());
  final frac = abs - whole;
  if (decimals > 0 && frac > 0.0001) {
    s += ',${(frac * 100).round().toString().padLeft(2, '0')}';
  }
  return neg ? '−$s' : s;
}

String fmtMoney(double v, String currency, {bool sign = false}) {
  final dec = currency == 'UZS' || currency == 'KZT' ? 0 : 2;
  final n = fmtNum(v, decimals: dec);
  final prefix = sign && v > 0 ? '+' : '';
  return currency == 'USD' ? '$prefix\$$n' : '$prefix$n ${currencySymbol(currency)}';
}

/// Kartochkalar uchun qisqa ko'rinish: 1.2 mln, 350 ming.
String fmtCompact(double v) {
  final a = v.abs();
  String s;
  if (a >= 1e9) {
    s = '${_trim(a / 1e9)} mlrd';
  } else if (a >= 1e6) {
    s = '${_trim(a / 1e6)} mln';
  } else if (a >= 1e3) {
    s = '${_trim(a / 1e3)} ming';
  } else {
    s = a.toStringAsFixed(0);
  }
  return v < 0 ? '−$s' : s;
}

String _trim(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s.replaceAll('.', ',');
}

const monthsUz = [
  'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun',
  'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr',
];
const weekdaysUz = ['Dushanba', 'Seshanba', 'Chorshanba', 'Payshanba', 'Juma', 'Shanba', 'Yakshanba'];
const weekdaysShortUz = ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'];

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String two(int n) => n.toString().padLeft(2, '0');

String fmtTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

String fmtDate(DateTime d, {bool withYear = false}) {
  final s = '${d.day} ${monthsUz[d.month - 1].toLowerCase()}';
  return withYear || d.year != DateTime.now().year ? '$s ${d.year}' : s;
}

/// "Bugun", "Kecha", "Ertaga" yoki sana.
String fmtDayLabel(DateTime d) {
  final now = DateTime.now();
  if (sameDay(d, now)) return 'Bugun';
  if (sameDay(d, now.subtract(const Duration(days: 1)))) return 'Kecha';
  if (sameDay(d, now.add(const Duration(days: 1)))) return 'Ertaga';
  return '${weekdaysUz[d.weekday - 1]}, ${fmtDate(d)}';
}

String fmtDue(DateTime d) => '${fmtDayLabel(d)}, ${fmtTime(d)}';

String greeting() {
  final h = DateTime.now().hour;
  if (h < 5) return 'Xayrli tun';
  if (h < 11) return 'Xayrli tong';
  if (h < 18) return 'Xayrli kun';
  return 'Xayrli kech';
}

/// Foydalanuvchi kiritgan "1 250 000" yoki "1,5" ni songa aylantiradi.
double? parseAmountInput(String s) {
  final t = s.replaceAll(RegExp(r'[\s  ]'), '').replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}
