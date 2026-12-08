import 'package:hamyon/ai/parser.dart';
import 'package:flutter_test/flutter_test.dart';

// backend/parser.test.js bilan bir xil holatlar.
void main() {
  final now = DateTime(2026, 11, 30, 13); // dushanba
  ParseResult p(String s) => parseText(s, now: now);

  test("Taksi 15 ming so'm", () {
    final r = p("Taksi 15 ming so'm");
    expect(r.kind, ParsedKind.expense);
    expect(r.amount, 15000);
    expect(r.category, 'transport');
    expect(r.currency, 'UZS');
  });

  test('Summa shakllari', () {
    expect(p('Tushlik 45 000').amount, 45000);
    expect(p('Benzin 45.000').amount, 45000);
    expect(p('non 8ming').amount, 8000);
    expect(p('kofe 25k').amount, 25000);
    expect(p('bozor ikki yuz ellik ming').amount, 250000);
    expect(p('ijara bir yarim million').amount, 1500000);
    expect(p("15 ming 500 so'm choy").amount, 15500);
    expect(p('taksi 15').guessed, true);
    expect(p('kiyim 50 dollar').currency, 'USD');
  });

  test('Daromad', () {
    final r = p('Oylik 8 million');
    expect(r.kind, ParsedKind.income);
    expect(r.amount, 8e6);
    expect(r.category, 'salary');
  });

  test('Qarzlar', () {
    final a = p('Akmalga 500 ming berdim');
    expect(a.kind, ParsedKind.debt);
    expect(a.person, 'Akmal');
    expect(a.tookDebt, false);
    final b = p('Sardordan 1 mln qarz oldim');
    expect(b.person, 'Sardor');
    expect(b.tookDebt, true);
    final c = p('akmal 200 ming qaytardi');
    expect(c.kind, ParsedKind.debt);
    expect(c.repay, true);
  });

  test('Vazifalar', () {
    final a = p('Ertaga soat 3 da bankka borish');
    expect(a.kind, ParsedKind.task);
    expect(DateTime.fromMillisecondsSinceEpoch(a.dueAt!), DateTime(2026, 12, 1, 15));
    expect(a.title, 'Bankka borish');
    final b = p("30 daqiqadan keyin onamga qo'ng'iroq qilish");
    expect(b.dueAt, now.add(const Duration(minutes: 30)).millisecondsSinceEpoch);
    final c = p('juma kuni 18:30 uchrashuv');
    expect(DateTime.fromMillisecondsSinceEpoch(c.dueAt!), DateTime(2026, 12, 4, 18, 30));
    final d = p('soat 10 da hisobot yozish');
    expect(DateTime.fromMillisecondsSinceEpoch(d.dueAt!), DateTime(2026, 12, 1, 10));
  });
}
