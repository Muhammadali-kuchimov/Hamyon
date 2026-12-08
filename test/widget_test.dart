import 'package:hamyon/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Pul formati', () {
    expect(fmtMoney(1250000, 'UZS'), "1 250 000 so'm");
    expect(fmtMoney(15.5, 'USD'), r'$15,50');
    expect(fmtCompact(1500000), '1,5 mln');
    expect(fmtCompact(45000), '45 ming');
    expect(parseAmountInput('1 250 000'), 1250000);
    expect(parseAmountInput('12,5'), 12.5);
  });
}
