import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/report.dart';
import 'package:mughal_dairy_milk/store.dart';

void main() {
  test('shop teen waqt received, rate-wise sale, kharche profit', () {
    final s = DairyStore()
      ..entries = [
        DairyEntry(id: '1', date: '2026-12-11', type: EType.farm, qty: 100),
        DairyEntry(
          id: '2',
          date: '2026-12-11',
          type: EType.chillerIn,
          qty: 100,
        ),
        DairyEntry(
          id: '3',
          date: '2026-12-11',
          type: EType.chillerOut,
          qty: 20,
          dest: 'shop1',
          session: 'subah',
        ),
        DairyEntry(
          id: '4',
          date: '2026-12-11',
          type: EType.chillerOut,
          qty: 15,
          dest: 'shop1',
          session: 'dopahar',
        ),
        DairyEntry(
          id: '5',
          date: '2026-12-11',
          type: EType.chillerOut,
          qty: 10,
          dest: 'shop1',
          session: 'shaam',
        ),
        DairyEntry(
          id: '6',
          date: '2026-12-11',
          type: EType.shopSale,
          qty: 10,
          rate: 165,
          shop: 1,
        ),
        DairyEntry(
          id: '7',
          date: '2026-12-11',
          type: EType.shopSale,
          qty: 10,
          rate: 180,
          shop: 1,
        ),
        DairyEntry(
          id: '8',
          date: '2026-12-11',
          type: EType.expense,
          amount: 500,
          dest: 'shop1',
          shop: 1,
          note: 'Bijli',
          createdAt: '2026-12-11T10:30:00',
        ),
        DairyEntry(
          id: '9',
          date: '2026-12-11',
          type: EType.expense,
          amount: 1000,
          dest: 'farm',
          note: 'Wanda',
          createdAt: '2026-12-11T09:00:00',
        ),
      ];
    expect(s.shopReceivedSession('2026-12-11', 1, 'subah'), 20);
    expect(s.shopReceivedSession('2026-12-11', 1, 'dopahar'), 15);
    expect(s.shopReceivedSession('2026-12-11', 1, 'shaam'), 10);
    expect(s.shopRemaining('2026-12-11', 1), 25);
    expect(s.shopRateBreakdown('2026-12-11', 1)[165]![1], 1650);
    expect(s.shopSaleAmount('2026-12-11', 1), 3450);
    expect(s.expensesFor('2026-12-11', dest: 'shop1'), 500);
    expect(s.expensesFor('2026-12-11', dest: 'farm'), 1000);
    expect(s.profit('2026-12-11'), 1950);
    final r = buildDailyReport(s, '2026-12-11');
    expect(r, contains('Morning 20.0 kg'));
    expect(r, contains('Rs 165: 10.0 kg = Rs 1650'));
    expect(r, contains('[shop1 10:30] Bijli: Rs 500'));
    expect(r, contains('Profit'));
  });
}
