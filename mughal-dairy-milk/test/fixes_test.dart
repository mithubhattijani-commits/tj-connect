import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/report.dart';
import 'package:mughal_dairy_milk/store.dart';

void main() {
  test('customer total milk amount paid balance auto', () {
    final s = DairyStore()
      ..customers = [Customer(id: 'c1', name: 'Ali', rate: 180)]
      ..entries = [
        DairyEntry(
          id: '1',
          date: '2026-12-09',
          type: EType.khataSale,
          qty: 10,
          rate: 180,
          customerId: 'c1',
        ),
        DairyEntry(
          id: '2',
          date: '2026-12-11',
          type: EType.khataSale,
          qty: 5,
          rate: 165,
          customerId: 'c1',
        ),
        DairyEntry(
          id: '3',
          date: '2026-12-11',
          type: EType.payment,
          amount: 1000,
          customerId: 'c1',
        ),
      ];
    expect(s.customerTotalMilk('c1', '2026-12-11'), 15);
    expect(s.customerTotalAmount('c1', '2026-12-11'), 2625);
    expect(s.customerTotalPaid('c1', '2026-12-11'), 1000);
    expect(s.customerBalance('c1', '2026-12-11'), 1625);
  });

  test('3 din chiller alert due aur report', () {
    final s = DairyStore()..lastChillerClearDate = '2026-12-08';
    s.entries = [
      DairyEntry(id: '1', date: '2026-12-09', type: EType.chillerIn, qty: 100),
      DairyEntry(
        id: '2',
        date: '2026-12-10',
        type: EType.chillerOut,
        qty: 80,
        dest: 'shop1',
      ),
      DairyEntry(
        id: '3',
        date: '2026-12-11',
        type: EType.shopSale,
        qty: 50,
        rate: 180,
        shop: 1,
      ),
      DairyEntry(
        id: '4',
        date: '2026-12-11',
        type: EType.khataSale,
        qty: 10,
        rate: 160,
        customerId: 'c1',
      ),
    ];
    expect(s.chillerClearDue('2026-12-10'), isFalse);
    expect(s.chillerClearDue('2026-12-11'), isTrue);
    final r = buildChillerThreeDayReport(s, '2026-12-11');
    expect(r, contains('2026-12-09 to 2026-12-11'));
    expect(r, contains('100.0 kg'));
    expect(r, contains('Rs 10600'));
    expect(r, contains('Rs 1600'));
  });
}
