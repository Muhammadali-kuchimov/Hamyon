// O'zbekcha erkin matnni (ovoz yoki yozuv) tuzilgan yozuvga aylantiradi.
// backend/parser.js bilan bir xil mantiq (u yerda testlar bor) — birini o'zgartirsangiz, ikkinchisini ham.

enum ParsedKind { expense, income, debt, task, unknown }

class ParseResult {
  final ParsedKind kind;
  final double? amount;
  final String? currency;
  final String? category;
  final String? person;
  final bool tookDebt; // true — men oldim; false — men berdim
  final bool repay;
  final int? dueAt;
  final String title;
  final String note;
  final bool guessed;

  const ParseResult({
    required this.kind,
    this.amount,
    this.currency,
    this.category,
    this.person,
    this.tookDebt = false,
    this.repay = false,
    this.dueAt,
    this.title = '',
    this.note = '',
    this.guessed = false,
  });

  factory ParseResult.fromJson(Map<String, dynamic> j) {
    final k = j['kind'] as String? ?? 'unknown';
    return ParseResult(
      kind: ParsedKind.values.firstWhere((e) => e.name == k, orElse: () => ParsedKind.unknown),
      amount: (j['amount'] as num?)?.toDouble(),
      currency: j['currency'] as String?,
      category: j['category'] as String?,
      person: j['person'] as String?,
      tookDebt: j['direction'] == 'took',
      repay: j['repay'] == true,
      dueAt: (j['dueAt'] as num?)?.toInt(),
      title: j['title'] as String? ?? '',
      note: j['note'] as String? ?? '',
      guessed: j['guessed'] == true,
    );
  }
}

const Map<String, double> _units = {
  'bir': 1, 'ikki': 2, 'uch': 3, "to'rt": 4, 'tort': 4, 'besh': 5, 'olti': 6, 'yetti': 7, 'sakkiz': 8,
  "to'qqiz": 9, 'toqqiz': 9, "o'n": 10, 'on': 10, 'yigirma': 20, "o'ttiz": 30, 'ottiz': 30, 'qirq': 40,
  'ellik': 50, 'oltmish': 60, 'yetmish': 70, 'sakson': 80, "to'qson": 90, 'toqson': 90,
};
const Map<String, double> _mult = {
  'ming': 1e3, 'mingta': 1e3, 'k': 1e3, 'mln': 1e6, 'million': 1e6, 'milyon': 1e6, 'mlrd': 1e9, 'milliard': 1e9,
};
const Map<String, String> _currency = {
  "so'm": 'UZS', 'som': 'UZS', 'sum': 'UZS', 'uzs': 'UZS', r'$': 'USD', 'dollar': 'USD', 'usd': 'USD',
  'rubl': 'RUB', 'rub': 'RUB', 'euro': 'EUR', 'yevro': 'EUR', 'eur': 'EUR',
};

const _incomeWords = ['oylik', 'maosh', 'ish haqi', 'avans', 'daromad', 'bonus', 'tushdi', 'keldi', 'sotdim', 'foyda', 'stipendiya', 'pensiya', 'mukofot'];
const _taskWords = ['eslat', 'borish', 'qilish', 'uchrashuv', "qo'ng'iroq", 'yozish', 'olib kel', "to'lash", 'kerak'];

const Map<String, List<String>> _expenseCats = {
  'transport': ['taksi', 'taxi', 'yandex', 'avtobus', 'metro', 'benzin', "yoqilg'i", 'propan', 'metan', 'mashina', 'parkovka'],
  'food': ['tushlik', 'nonushta', 'kechki ovqat', 'ovqat', 'kafe', 'restoran', 'non', "go'sht", 'bozor', 'oziq', 'choy', 'kofe', 'osh', 'somsa', 'lavash', 'burger', 'pitsa', 'produkt', 'supermarket', 'korzinka', 'makro'],
  'home': ['ijara', 'kvartira', 'kommunal', 'svet', 'gaz', 'suv', 'elektr', 'internet', 'uy'],
  'phone': ['telefon', 'aloqa', 'paynet', 'mobil', 'tarif'],
  'shopping': ['kiyim', 'oyoq kiyim', 'poyabzal', 'xarid', "sovg'a", 'texnika'],
  'health': ['dori', 'apteka', 'dorixona', 'shifokor', 'doktor', 'klinika', 'tish'],
  'education': ['kurs', 'kitob', "o'qish", 'kontrakt', 'repetitor', 'maktab', "bog'cha"],
  'fun': ['kino', "o'yin", 'dam olish', 'sayohat', 'konsert', 'obuna'],
  'credit': ['kredit', "bo'lib to'lash", "nasiya to'lov"],
};
const Map<String, List<String>> _incomeCats = {
  'salary': ['oylik', 'maosh', 'ish haqi', 'avans'],
  'business': ['sotdim', 'savdo', 'foyda', 'buyurtma'],
  'gift': ["sovg'a", 'mukofot', 'bonus'],
};
const Map<String, int> _weekdays = {
  'dushanba': 1, 'seshanba': 2, 'chorshanba': 3, 'payshanba': 4, 'juma': 5, 'shanba': 6, 'yakshanba': 7,
};
const _stopPerson = {
  'bankka', 'uyga', 'ishga', "do'konga", 'bozorga', 'kafega', 'maktabga', "bog'chaga", 'kartaga', 'kartadan',
  'bankdan', 'uydan', 'ishdan', 'bozordan', 'telefonga', 'soatga', 'ertaga', 'kunga', 'oyga',
};

String _normalize(String s) =>
    s.replaceAll(RegExp(r"[ʻʼ’‘`´]"), "'").replaceAll(RegExp(r'\s+'), ' ').trim();

bool _has(String text, List<String> words) => words.any(text.contains);

String _pickCategory(String text, Map<String, List<String>> map, String fallback) {
  for (final e in map.entries) {
    if (_has(text, e.value)) return e.key;
  }
  return fallback;
}

String _cap(String s) {
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _Time {
  final int? dueAt;
  final String rest;
  _Time(this.dueAt, this.rest);
}

_Time _extractTime(String lower, DateTime now) {
  var rest = lower;
  int? day;
  int? hour;
  var minute = 0;
  var found = false;
  int? relativeMs;

  final rel = RegExp(r'(\d+)\s*(daqiqa|minut|soat)(dan)?\s*keyin').firstMatch(rest);
  if (rel != null) {
    final n = int.parse(rel.group(1)!);
    relativeMs = rel.group(2) == 'soat' ? n * 3600000 : n * 60000;
    rest = rest.replaceFirst(rel.group(0)!, ' ');
    found = true;
  }
  const dayWords = [('bugun', 0), ('ertaga', 1), ('indinga', 2), ('indin', 2)];
  for (final (w, d) in dayWords) {
    final re = RegExp('\\b$w\\b');
    if (re.hasMatch(rest)) {
      day = d;
      rest = rest.replaceFirst(re, ' ');
      found = true;
      break;
    }
  }
  if (day == null) {
    for (final e in _weekdays.entries) {
      final re = RegExp('\\b${e.key}(ga|da|kuni)?\\b');
      if (re.hasMatch(rest)) {
        var diff = (e.value - now.weekday + 7) % 7;
        if (diff == 0) diff = 7;
        day = diff;
        rest = rest.replaceFirst(re, ' ');
        found = true;
        break;
      }
    }
  }
  var m = RegExp(r'soat\s*(\d{1,2})(?:[:.](\d{2}))?\s*(da|ga|larda)?').firstMatch(rest);
  m ??= RegExp(r'\b(\d{1,2})[:](\d{2})\s*(da|ga)?').firstMatch(rest);
  if (m != null) {
    hour = int.parse(m.group(1)!);
    minute = m.group(2) != null ? int.parse(m.group(2)!) : 0;
    rest = rest.replaceFirst(m.group(0)!, ' ');
    found = true;
  }
  if (!found) return _Time(null, lower);
  if (relativeMs != null) return _Time(now.millisecondsSinceEpoch + relativeMs, rest);

  final evening = RegExp(r'kechqurun|kechki|tushdan keyin').hasMatch(rest);
  final morning = rest.contains('ertalab');
  rest = rest.replaceAll(RegExp(r'kechqurun|ertalab|tushdan keyin'), ' ');
  if (hour != null && hour < 12 && (evening || (!morning && hour <= 7))) hour += 12;
  hour ??= evening ? 19 : 9;

  var d = DateTime(now.year, now.month, now.day + (day ?? 0), hour, minute);
  if (day == null && !d.isAfter(now)) d = DateTime(d.year, d.month, d.day + 1, d.hour, d.minute);
  return _Time(d.millisecondsSinceEpoch, rest);
}

class _Num {
  final double value;
  final String suffix;
  final String raw;
  _Num(this.value, this.suffix, this.raw);
}

_Num? _parseNumberToken(String tok) {
  final m = RegExp(r"^(\d+(?:[.,]\d+)*)([a-z'$.]*)$").firstMatch(tok);
  if (m == null) return null;
  final raw = m.group(1)!;
  double value;
  if (RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(raw)) {
    value = double.parse(raw.replaceAll(RegExp(r'[.,]'), ''));
  } else {
    value = double.tryParse(raw.replaceFirst(',', '.')) ?? 0;
  }
  return _Num(value, m.group(2) ?? '', raw);
}

class _Amount {
  final double? amount;
  final String? currency;
  final bool guessed;
  _Amount(this.amount, this.currency, this.guessed);
}

_Amount _extractAmount(String text) {
  final toks = text.split(' ').where((t) => t.isNotEmpty).toList();
  double total = 0, current = 0;
  var started = false, hadMult = false;
  String? currency;
  for (var i = 0; i < toks.length; i++) {
    final t = toks[i].replaceAll(RegExp(r'[,;!?]+$'), '');
    final n = _parseNumberToken(t);
    if (n != null) {
      if (started && current > 0) break;
      started = true;
      current += n.value;
      while (n.suffix.isEmpty &&
          RegExp(r'^\d{1,3}$').hasMatch(n.raw) &&
          i + 1 < toks.length &&
          RegExp(r'^\d{3}$').hasMatch(toks[i + 1])) {
        current = current * 1000 + int.parse(toks[i + 1]);
        i++;
      }
      if (n.suffix.isNotEmpty) {
        final s = n.suffix.replaceAll(RegExp(r'\.$'), '');
        if (_mult.containsKey(s)) {
          total += (current == 0 ? 1 : current) * _mult[s]!;
          current = 0;
          hadMult = true;
        } else if (_currency.containsKey(s)) {
          currency = _currency[s];
          break;
        }
      }
      continue;
    }
    final w = t.replaceAll(RegExp(r'\.$'), '');
    if (_units.containsKey(w)) {
      started = true;
      current += _units[w]!;
      continue;
    }
    if (w == 'yuz') {
      started = true;
      current = (current == 0 ? 1 : current) * 100;
      continue;
    }
    if (w == 'yarim' && started) {
      current += 0.5;
      continue;
    }
    if (w == 'yarim' && !started && i + 1 < toks.length && _mult.containsKey(toks[i + 1])) {
      started = true;
      current = 0.5;
      continue;
    }
    if (started && _mult.containsKey(w)) {
      total += (current == 0 ? 1 : current) * _mult[w]!;
      current = 0;
      hadMult = true;
      continue;
    }
    if (started && _currency.containsKey(w)) {
      currency = _currency[w];
      break;
    }
    if (!started && _currency.containsKey(w)) {
      currency = _currency[w];
      continue;
    }
    if (started) break;
  }
  var amount = total + current;
  if (!started || amount <= 0) return _Amount(null, currency, false);
  var guessed = false;
  if (!hadMult && (currency == null || currency == 'UZS') && amount < 1000) {
    amount *= 1000;
    guessed = true;
  }
  return _Amount((amount * 100).roundToDouble() / 100, currency, guessed);
}

class _Person {
  final String name;
  final String suffix;
  _Person(this.name, this.suffix);
}

_Person? _extractPerson(String original) {
  final toks = original.split(RegExp(r'\s+'));
  final cap = RegExp(r"^([A-ZА-ЯЎҚҒҲ][\p{L}']+?)(ga|ka|qa|dan|ning|ni)$", unicode: true);
  for (final raw in toks) {
    final t = raw.replaceAll(RegExp(r'[,.!?;:]+$'), '');
    if (_stopPerson.contains(t.toLowerCase())) continue;
    final m = cap.firstMatch(t);
    if (m != null && m.group(1)!.length >= 2) return _Person(m.group(1)!, m.group(2)!);
  }
  final lowerAll = original.toLowerCase();
  if (RegExp(r'berdim|oldim|qaytar|qarz').hasMatch(lowerAll)) {
    for (final raw in toks) {
      final low = raw.toLowerCase().replaceAll(RegExp(r'[,.!?;:]+$'), '');
      if (_stopPerson.contains(low)) continue;
      final m = RegExp(r"^([a-z']{3,}?)(ga|dan)$").firstMatch(low);
      if (m != null) return _Person(_cap(m.group(1)!), m.group(2)!);
    }
  }
  return null;
}

ParseResult parseText(String input, {DateTime? now}) {
  now ??= DateTime.now();
  final original = _normalize(input);
  final lower = original.toLowerCase();
  if (lower.isEmpty) return const ParseResult(kind: ParsedKind.unknown);

  final time = _extractTime(lower, now);
  final amt = _extractAmount(time.rest);
  var person = _extractPerson(original);
  final repayWord = lower.contains('qaytardi');
  if (person == null && repayWord) {
    final first = lower.split(' ').first;
    if (RegExp(r"^[a-z']{3,}$").hasMatch(first) && !_units.containsKey(first)) person = _Person(_cap(first), '');
  }

  final isDebt = RegExp(r'qarz|nasiya').hasMatch(lower) ||
      repayWord ||
      (person != null && RegExp(r'berdim|oldim').hasMatch(lower));
  if (isDebt && amt.amount != null) {
    var took = false, repay = false;
    if (lower.contains('qaytardim')) {
      took = true;
      repay = true;
    } else if (lower.contains('qaytardi')) {
      repay = true;
    } else if (lower.contains('oldim') || person?.suffix == 'dan') {
      took = true;
    }
    return ParseResult(
      kind: ParsedKind.debt,
      amount: amt.amount,
      currency: amt.currency,
      person: person?.name,
      tookDebt: took,
      repay: repay,
      dueAt: time.dueAt,
      note: original,
      guessed: amt.guessed,
    );
  }

  if (time.dueAt != null || (amt.amount == null && (_has(lower, _taskWords) || lower.split(' ').length >= 2))) {
    var title = time.rest.replaceAll(RegExp(r"\beslat(ib qo'y|ing|ib qo'ying|asan|)\b"), ' ');
    title = _cap(title.replaceAll(RegExp(r'\s(da|ga)\s'), ' '));
    return ParseResult(
      kind: ParsedKind.task,
      title: title.isEmpty ? _cap(original) : title,
      dueAt: time.dueAt,
      amount: amt.amount,
      note: original,
    );
  }

  if (amt.amount == null) return ParseResult(kind: ParsedKind.unknown, note: original);

  if (_has(lower, _incomeWords)) {
    return ParseResult(
      kind: ParsedKind.income,
      amount: amt.amount,
      currency: amt.currency,
      category: _pickCategory(lower, _incomeCats, 'other_income'),
      note: original,
      guessed: amt.guessed,
    );
  }
  return ParseResult(
    kind: ParsedKind.expense,
    amount: amt.amount,
    currency: amt.currency,
    category: _pickCategory(lower, _expenseCats, 'other'),
    note: original,
    guessed: amt.guessed,
  );
}
