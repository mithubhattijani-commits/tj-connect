import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/khata_features.dart';
import 'package:mughal_dairy_milk/store.dart';

Customer cust(
  String id,
  String name, {
  String phone = '',
  double rate = 180,
  double opening = 0,
}) => Customer(
  id: id,
  name: name,
  phone: phone,
  rate: rate,
  openingBalance: opening,
);

DairyEntry milk(String id, String date, String cid, double kg, double rate) =>
    DairyEntry(
      id: id,
      date: date,
      type: EType.khataSale,
      qty: kg,
      rate: rate,
      customerId: cid,
    );

DairyEntry dahi(String id, String date, String cid, double kg, double rate) =>
    DairyEntry(
      id: id,
      date: date,
      type: EType.dahiSale,
      qty: kg,
      rate: rate,
      customerId: cid,
    );

DairyEntry pay(String id, String date, String cid, double amount) => DairyEntry(
  id: id,
  date: date,
  type: EType.payment,
  amount: amount,
  customerId: cid,
);

void main() {
  group('payModeLabel', () {
    test('contract modes + purani khaali entry cash', () {
      expect(payModeLabel(''), 'Cash / نقد');
      expect(payModeLabel('cash'), 'Cash / نقد');
      expect(payModeLabel('jazzcash'), contains('JazzCash'));
      expect(payModeLabel('easypaisa'), contains('EasyPaisa'));
      expect(payModeLabel('bank'), contains('Bank'));
      expect(khataPayModes, ['cash', 'jazzcash', 'easypaisa', 'bank']);
    });
  });

  group('udhaar age 7/15/30', () {
    test('thresholds', () {
      expect(udhaarAgeForDays(null), UdhaarAge.none);
      expect(udhaarAgeForDays(6), UdhaarAge.none);
      expect(udhaarAgeForDays(7), UdhaarAge.week);
      expect(udhaarAgeForDays(14), UdhaarAge.week);
      expect(udhaarAgeForDays(15), UdhaarAge.fortnight);
      expect(udhaarAgeForDays(29), UdhaarAge.fortnight);
      expect(udhaarAgeForDays(30), UdhaarAge.month);
      expect(UdhaarAge.month.color, isNot(UdhaarAge.week.color));
    });

    test('oldest unpaid FIFO: payment purani debt pehle khatam kare', () {
      final c = cust('c1', 'Ali');
      final entries = [
        milk('1', '2026-11-01', 'c1', 10, 100), // Rs 1000
        milk('2', '2026-11-20', 'c1', 10, 100), // Rs 1000
        pay('3', '2026-11-25', 'c1', 1000), // pehli wali clear
      ];
      final s = summarizeCustomer(c, entries, upToDate: '2026-12-01');
      expect(s.balance, 1000);
      expect(s.oldestUnpaidDate, '2026-11-20');
      expect(s.udhaarDays, 11);
      expect(s.age, UdhaarAge.week);
    });

    test('partial payment par oldest date wahi rehti hai', () {
      final c = cust('c1', 'Ali');
      final s = summarizeCustomer(c, [
        milk('1', '2026-11-01', 'c1', 10, 100),
        pay('2', '2026-11-10', 'c1', 400),
      ], upToDate: '2026-12-01');
      expect(s.balance, 600);
      expect(s.oldestUnpaidDate, '2026-11-01');
      expect(s.udhaarDays, 30);
      expect(s.age, UdhaarAge.month);
    });

    test('opening unpaid = purana udhaar, date maloom nahi', () {
      final c = cust('c1', 'Ali', opening: 5000);
      final s = summarizeCustomer(c, const [], upToDate: '2026-12-12');
      expect(s.balance, 5000);
      expect(s.oldestUnpaidIsOpening, isTrue);
      expect(s.oldestUnpaidDate, isNull);
      expect(s.isOldDue(), isTrue);
    });

    test('advance: zyada payment, balance negative, koi udhaar nahi', () {
      final c = cust('c1', 'Ali');
      final s = summarizeCustomer(c, [
        milk('1', '2026-12-01', 'c1', 5, 200),
        pay('2', '2026-12-02', 'c1', 3000),
      ], upToDate: '2026-12-12');
      expect(s.balance, -2000);
      expect(s.isAdvance, isTrue);
      expect(s.advanceAmount, 2000);
      expect(s.age, UdhaarAge.none);
      expect(s.isOldDue(), isFalse);
    });

    test('opening advance pehli sale cover kare', () {
      final c = cust('c1', 'Ali', opening: -1000);
      final s = summarizeCustomer(c, [
        milk('1', '2026-12-10', 'c1', 10, 100),
      ], upToDate: '2026-12-12');
      expect(s.balance, 0);
      expect(s.isClear, isTrue);
      expect(s.oldestUnpaidDate, isNull);
    });
  });

  group('search / filter / sort', () {
    final customers = [
      cust('a', 'Ali Raza', phone: '03091234567'),
      cust('b', 'Bilal', phone: '923215555555'),
      cust('c', 'Chacha', phone: '03330000000'),
    ];
    final entries = [
      milk('1', '2026-12-11', 'a', 10, 200), // baqaya 2000, taaza
      milk('2', '2026-11-01', 'b', 25, 200), // baqaya 5000, purana
      pay('3', '2026-12-01', 'c', 1000), // advance -1000
    ];

    test('sort baqaya descending', () {
      final r = filterKhata(
        customers: customers,
        entries: entries,
        today: '2026-12-12',
      );
      expect(r.map((s) => s.customer.id).toList(), ['b', 'a', 'c']);
    });

    test('filter baqaya aur purana udhaar', () {
      final due = filterKhata(
        customers: customers,
        entries: entries,
        today: '2026-12-12',
        filter: KhataFilter.due,
      );
      expect(due.map((s) => s.customer.id).toList(), ['b', 'a']);
      final old = filterKhata(
        customers: customers,
        entries: entries,
        today: '2026-12-12',
        filter: KhataFilter.oldDue,
      );
      expect(old.map((s) => s.customer.id).toList(), ['b']);
    });

    test('search naam aur phone (0309 / 92309 dono)', () {
      List<String> q(String query) => filterKhata(
        customers: customers,
        entries: entries,
        today: '2026-12-12',
        query: query,
      ).map((s) => s.customer.id).toList();
      expect(q('ali'), ['a']);
      expect(q('0309123'), ['a']);
      expect(q('92309123'), ['a']);
      expect(q('5555'), ['b']);
      expect(q('xyz'), isEmpty);
    });
  });

  group('date-wise hisaab do lines', () {
    final c = cust('c1', 'Ali', opening: 500);
    final entries = [
      milk('1', '2026-12-01', 'c1', 10, 180), // 1800
      dahi('2', '2026-12-01', 'c1', 2, 250), // 500 alag
      pay('3', '2026-12-01', 'c1', 1000),
      milk('4', '2026-12-02', 'c1', 5, 180), // 900
      pay('5', '2026-12-03', 'c1', 5000), // advance ho jaye
      milk('6', '2026-12-02', 'other', 99, 180), // doosra customer ignore
    ];

    test('grouping, dahi alag, cumulative opening samet', () {
      final days = dateWiseHisaab(
        customer: c,
        entries: entries,
        newestFirst: false,
      );
      expect(days.length, 3);
      final d1 = days[0];
      expect(d1.date, '2026-12-01');
      expect(d1.milkKg, 10);
      expect(d1.milkAmount, 1800);
      expect(d1.dahiKg, 2);
      expect(d1.dahiAmount, 500);
      expect(d1.paymentAmount, 1000);
      expect(d1.balanceBefore, 500); // opening
      expect(d1.balanceAfter, 500 + 1800 + 500 - 1000);
      expect(days[1].balanceAfter, 1800 + 900);
      expect(days[2].balanceAfter, 2700 - 5000);
      expect(days[2].isAdvanceAfter, isTrue);
      expect(days[2].hasMilk, isFalse);
      expect(days[2].hasPayment, isTrue);
    });

    test('newest first default aur range mein cumulative carry', () {
      final all = dateWiseHisaab(customer: c, entries: entries);
      expect(all.first.date, '2026-12-03');
      final ranged = dateWiseHisaab(
        customer: c,
        entries: entries,
        from: '2026-12-02',
        to: '2026-12-02',
      );
      expect(ranged.single.balanceBefore, 1800); // pehle ka hisaab samet
      expect(ranged.single.balanceAfter, 2700);
    });
  });

  group('statement + reminder', () {
    final c = cust('c1', 'Ali Raza', phone: '03091234567', opening: 500);
    final entries = [
      milk('1', '2026-12-01', 'c1', 10, 180),
      dahi('2', '2026-12-01', 'c1', 2, 250),
      pay('3', '2026-12-02', 'c1', 1000),
    ];

    test('statement date lines, totals, baqaya', () {
      final t = customerStatementText(customer: c, entries: entries);
      expect(t, contains('Ali Raza'));
      expect(t, contains('2026-12-01'));
      expect(t, contains('Milk / دودھ: 10 kg = Rs 1,800'));
      expect(t, contains('Yogurt / دہی: 2 kg = Rs 500'));
      expect(t, contains('Paid / وصول: Rs 1,000 (Cash / نقد)'));
      expect(t, contains('Balance Due / بقایا: Rs 1,800'));
    });

    test('statement range: previous balance alag', () {
      final t = customerStatementText(
        customer: c,
        entries: entries,
        from: '2026-12-02',
        to: '2026-12-02',
      );
      expect(t, contains('Previous Balance / پچھلا بقایا: Rs 2,800'));
      expect(t, contains('Balance Due / بقایا: Rs 1,800'));
    });

    test('advance statement aur reminder', () {
      final adv = [pay('9', '2026-12-05', 'c1', 10000)];
      final t = customerStatementText(customer: c, entries: adv);
      expect(t, contains('Advance / ایڈوانس: Rs 9,500'));
      final r = khataReminderText(customer: c, balance: -9500);
      expect(r, contains('Advance'));
      expect(r, contains('Rs 9,500'));
    });

    test('reminder baqaya + din', () {
      final r = khataReminderText(customer: c, balance: 1800, udhaarDays: 20);
      expect(r, contains('Rs 1,800'));
      expect(r, contains('20 din'));
      expect(khataReminderText(customer: c, balance: 0), contains('clear'));
    });
  });

  group('widgets', () {
    testWidgets('KhataBox: naam/kg/baqaya/badge + icon callbacks', (
      tester,
    ) async {
      var milkTaps = 0, payTaps = 0, boxTaps = 0, waTaps = 0;
      final c = cust('c1', 'Ali Raza', phone: '03091234567');
      final s = summarizeCustomer(
        c,
        [milk('1', '2026-11-20', 'c1', 10, 180)],
        upToDate: '2026-12-12', // 22 din purana
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KhataBox(
              summary: s,
              onTap: () => boxTaps++,
              onAddMilk: () => milkTaps++,
              onReceivePayment: () => payTaps++,
              onWhatsApp: () => waTaps++,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Ali Raza'), findsOneWidget);
      expect(find.text('10 kg'), findsOneWidget);
      expect(find.text('Rs 1,800'), findsOneWidget);
      expect(find.textContaining('22 days due'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.local_drink));
      await tester.tap(find.text('Rs'));
      await tester.tap(find.byIcon(Icons.chat));
      expect(milkTaps, 1);
      expect(payTaps, 1);
      expect(waTaps, 1);
      expect(boxTaps, 0); // icon tap box tap nahi chalaye

      await tester.tap(find.text('Ali Raza'));
      expect(boxTaps, 1);
    });

    testWidgets('KhataBox advance green label', (tester) async {
      final c = cust('c1', 'Bilal');
      final s = summarizeCustomer(c, [
        pay('1', '2026-12-01', 'c1', 2000),
      ], upToDate: '2026-12-12');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: KhataBox(summary: s)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Advance / ایڈوانس'), findsOneWidget);
      expect(find.text('Rs 2,000'), findsOneWidget);
      final text = tester.widget<Text>(find.text('Rs 2,000'));
      expect(text.style!.color, const Color(0xFF1B7A43));
    });

    testWidgets('DateHisaabBox do lines + dahi + tap callbacks', (
      tester,
    ) async {
      var milkTaps = 0, payTaps = 0;
      final c = cust('c1', 'Ali', opening: 500);
      final day = dateWiseHisaab(
        customer: c,
        entries: [
          milk('1', '2026-12-01', 'c1', 10, 180),
          dahi('2', '2026-12-01', 'c1', 2, 250),
          pay('3', '2026-12-01', 'c1', 1000),
        ],
      ).single;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DateHisaabBox(
              hisaab: day,
              onMilkTap: () => milkTaps++,
              onPaymentTap: () => payTaps++,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('2026-12-01'), findsOneWidget);
      expect(find.textContaining('Milk Received'), findsOneWidget);
      expect(find.text('10 kg • Rs 1,800'), findsOneWidget);
      expect(find.textContaining('Yogurt / دہی'), findsOneWidget);
      expect(find.textContaining('Payment Received'), findsOneWidget);
      expect(find.text('Rs 1,800'), findsOneWidget); // cumulative baqaya

      await tester.tap(find.text('10 kg • Rs 1,800'));
      await tester.tap(find.text('Rs 1,000'));
      expect(milkTaps, 1);
      expect(payTaps, 1);
    });
  });
}
