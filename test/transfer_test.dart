import 'package:flutter_test/flutter_test.dart';
import 'package:hamyon/data/models.dart';

void main() {
  test("O'tkazma map orqali to'liq tiklanadi", () {
    final t = Transfer(fromId: 'cash', toId: 'card', amount: 100, toAmount: 1200000, fee: 2, note: 'Kurs', feeTxnId: 'f1');
    final back = Transfer.fromMap(t.id, t.toMap());
    expect(back.fromId, 'cash');
    expect(back.toId, 'card');
    expect(back.amount, 100);
    expect(back.toAmount, 1200000);
    expect(back.fee, 2);
    expect(back.feeTxnId, 'f1');
    expect(back.date, t.date);
  });

  test("toAmount berilmasa, amount'ga teng", () {
    expect(Transfer(fromId: 'a', toId: 'b', amount: 50).toAmount, 50);
    expect(Transfer.fromMap('x', {'fromId': 'a', 'toId': 'b', 'amount': 70}).toAmount, 70);
  });

  test('Hisob va yozuvdagi accountId saqlanadi', () {
    final a = Account(name: 'Humo', emoji: '💳', currency: 'UZS', initialBalance: 500000);
    final ab = Account.fromMap(a.id, a.toMap());
    expect(ab.name, 'Humo');
    expect(ab.initialBalance, 500000);
    expect(ab.archived, false);

    final tx = Txn(type: TxnType.expense, amount: 10, categoryId: 'food', accountId: a.id);
    expect(Txn.fromMap(tx.id, tx.toMap()).accountId, a.id);
    // Eski yozuvlarda accountId bo'lmaydi
    final old = Txn(type: TxnType.expense, amount: 10, categoryId: 'food');
    expect(old.toMap().containsKey('accountId'), false);
    expect(Txn.fromMap(old.id, old.toMap()).accountId, '');
  });
}
