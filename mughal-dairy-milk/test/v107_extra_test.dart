import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/assistant_parser.dart';
import 'package:mughal_dairy_milk/extra_features.dart';

ExtraEntry e(
  String id,
  String date,
  String type, {
  double qty = 0,
  double rate = 0,
  double amount = 0,
  int? shop,
  String? customerId,
  String? dest,
  String? session,
  String payMode = '',
  String? refId,
}) => ExtraEntry(
  id: id,
  date: date,
  type: type,
  qty: qty,
  rate: rate,
  amount: amount,
  shop: shop,
  customerId: customerId,
  dest: dest,
  session: session,
  payMode: payMode,
  refId: refId,
);

void main() {
  group('dayCloseExpectedCash', () {
    test('shop cash + khata cash - cash kharcha; online aur shop2 bahar', () {
      final entries = [
        e('1', '2026-12-12', 'shopSale', qty: 20, rate: 180, shop: 1),
        e(
          '2',
          '2026-12-12',
          'shopSale',
          qty: 10,
          rate: 180,
          shop: 1,
          payMode: 'jazzcash',
        ),
        e('3', '2026-12-12', 'shopSale', qty: 99, rate: 180, shop: 2),
        e('4', '2026-12-12', 'dahiSale', qty: 5, rate: 200, shop: 1),
        e('5', '2026-12-12', 'dahiSale', qty: 5, rate: 200, customerId: 'c1'),
        e('6', '2026-12-12', 'payment', amount: 5000, customerId: 'c1'),
        e(
          '7',
          '2026-12-12',
          'payment',
          amount: 3000,
          customerId: 'c1',
          payMode: 'bank',
        ),
        e('8', '2026-12-12', 'expense', amount: 2000),
        e('9', '2026-12-12', 'expense', amount: 1000, payMode: 'easypaisa'),
        e('10', '2026-12-11', 'shopSale', qty: 50, rate: 180, shop: 1),
      ];
      final r = dayCloseExpectedCash(entries, '2026-12-12');
      expect(r.shopCashSale, 3600 + 1000);
      expect(r.khataCashPayment, 5000);
      expect(r.cashExpense, 2000);
      expect(r.expectedCash, 7600);
      expect(r.difference(7500), -100);
    });
  });

  group('supplier baqaya', () {
    test('opening + khareed - adaigi, refId se', () {
      const s = ExtraSupplier(
        id: 's1',
        name: 'Ahmed Wanda',
        openingBalance: 10000,
      );
      final entries = [
        e(
          '1',
          '2026-12-10',
          'supplierPurchase',
          qty: 500,
          rate: 120,
          refId: 's1',
        ),
        e('2', '2026-12-11', 'supplierPayment', amount: 40000, refId: 's1'),
        e('3', '2026-12-11', 'supplierPayment', amount: 9999, refId: 's2'),
      ];
      final b = supplierBalance(s, entries);
      expect(b.purchased, 60000);
      expect(b.paid, 40000);
      expect(b.balance, 30000);
    });
  });

  group('chiller temp/clean', () {
    test('temp aakhri + aaj darj + high warning', () {
      final entries = [
        e('1', '2026-12-11', 'chillerTemp', qty: 4, session: 'subah'),
        e('2', '2026-12-12', 'chillerTemp', qty: 8, session: 'dopahar'),
      ];
      final st = chillerTempStatus(entries, DateTime(2026, 12, 12));
      expect(st.lastTempC, 8);
      expect(st.recordedToday, isTrue);
      expect(st.isHigh, isTrue);
    });

    test('safai 3 din baad due, overdue ginna', () {
      final entries = [e('1', '2026-12-08', 'chillerClean')];
      final due = chillerCleanStatus(entries, DateTime(2026, 12, 11));
      expect(due.dueDate, '2026-12-11');
      expect(due.isDue, isTrue);
      expect(due.overdueDays, 0);
      final late = chillerCleanStatus(entries, DateTime(2026, 12, 13));
      expect(late.overdueDays, 2);
      final never = chillerCleanStatus([], DateTime(2026, 12, 13));
      expect(never.isDue, isTrue);
      expect(never.lastCleanDate, isNull);
    });
  });

  group('dahi batch', () {
    test('expiry date+2, purani pehle bikti hai (FIFO)', () {
      final entries = [
        e('b1', '2026-12-10', 'dahiMade', qty: 10),
        e('b2', '2026-12-12', 'dahiMade', qty: 8),
        e('s1', '2026-12-12', 'dahiSale', qty: 12, shop: 1),
      ];
      final batches = dahiBatches(entries, DateTime(2026, 12, 12));
      // Bachi hui pehle: b2 (6 kg baki), phir soldOut b1.
      expect(batches.first.entryId, 'b2');
      expect(batches.first.remainingKg, 6);
      expect(batches.first.expiryDate, '2026-12-14');
      expect(batches.first.state, DahiBatchState.fresh);
      expect(batches.last.entryId, 'b1');
      expect(batches.last.state, DahiBatchState.soldOut);
      expect(batches.last.expiryDate, '2026-12-12');
    });

    test('bachi hui purani dahi expired', () {
      final entries = [e('b1', '2026-12-09', 'dahiMade', qty: 5)];
      final b = dahiBatches(entries, DateTime(2026, 12, 12)).single;
      expect(b.expiryDate, '2026-12-11');
      expect(b.state, DahiBatchState.expired);
      expect(b.remainingKg, 5);
    });
  });

  group('entry miss reminders', () {
    test('waqt guzarne par miss, darj ho to nahi', () {
      final now = DateTime(2026, 12, 12, 22, 0);
      final entries = [
        e('1', '2026-12-12', 'farm', qty: 50, session: 'subah'),
        e(
          '2',
          '2026-12-12',
          'chillerOut',
          qty: 20,
          session: 'subah',
          dest: 'shop1',
        ),
      ];
      final codes = dueEntryReminders(entries, now).map((r) => r.rule.code);
      expect(codes, containsAll(['chillerTemp', 'shopShaam', 'dayClose']));
      expect(codes, isNot(contains('farmSubah')));
      expect(codes, isNot(contains('shopSubah')));
      // Subah 8 baje kuch due nahi.
      expect(dueEntryReminders([], DateTime(2026, 12, 12, 8)), isEmpty);
    });
  });

  group('purana udhaar', () {
    test('FIFO oldest unpaid, 30 din se purana', () {
      const c = ExtraCustomer(id: 'c1', name: 'Ahmed');
      const fresh = ExtraCustomer(id: 'c2', name: 'Bilal');
      final entries = [
        e('1', '2026-10-01', 'khataSale', qty: 10, rate: 180, customerId: 'c1'),
        e('2', '2026-12-01', 'khataSale', qty: 10, rate: 180, customerId: 'c1'),
        e('3', '2026-11-01', 'payment', amount: 1800, customerId: 'c1'),
        e('4', '2026-12-10', 'khataSale', qty: 5, rate: 180, customerId: 'c2'),
      ];
      final old = oldUdhaar([c, fresh], entries, DateTime(2026, 12, 12));
      // Ahmed ki Oct wali sale ada ho gayi, Dec wali sirf 11 din purani:
      // purana udhaar nahi. Bilal bhi naya hai.
      expect(old, isEmpty);

      final unpaid = oldUdhaar(
        [c],
        entries.where((x) => x.id != '3').toList(),
        DateTime(2026, 12, 12),
      );
      expect(unpaid.single.balance, 3600);
      expect(unpaid.single.oldestUnpaidDate, '2026-10-01');
      expect(unpaid.single.ageDays, 72);
    });
  });

  group('Jaani parser: aik shop', () {
    test('shop baghair number ke sale', () {
      final c = parseAssistantCommand('shop par 20 kilo doodh 180 rate becha');
      expect(c.intent, AssistantIntent.shopSale);
      expect(c.shop, 1);
      expect(c.qtyKg, 20);
      expect(c.isComplete, isTrue);
    });

    test('shop 2 bole to wahi shop + warning', () {
      final c = parseAssistantCommand(
        'shop 2 par 20 kilo doodh 180 rate becha',
      );
      expect(c.intent, AssistantIntent.shopSale);
      expect(c.shop, 1);
      expect(c.warnings.join(), contains('aik shop'));
      final out = parseAssistantCommand(
        'chiller se shaam 25 kilo shop 2 ko bheja',
      );
      expect(out.dest, 'shop1');
      expect(out.shop, 1);
      final kh = parseAssistantCommand('shop 2 bijli kharcha 2000 rupay');
      expect(kh.dest, 'shop1');
    });

    test('doosri dukaan bhi wahi shop', () {
      final c = parseAssistantCommand(
        'doosri dukaan par 10 kilo 180 rate becha',
      );
      expect(c.shop, 1);
      expect(c.warnings, isNotEmpty);
    });
  });

  group('Jaani parser: naye intents', () {
    const suppliers = [AssistantSupplier(id: 's1', name: 'Ahmed Wanda')];

    test('supplier se wanda khareed', () {
      final c = parseAssistantCommand(
        'supplier Ahmed se 500 kilo wanda 120 rate khareeda',
        suppliers: suppliers,
      );
      expect(c.intent, AssistantIntent.supplierPurchase);
      expect(c.entryType, 'supplierPurchase');
      expect(c.supplierId, 's1');
      expect(c.qtyKg, 500);
      expect(c.rate, 120);
      expect(c.toEntryMap()['refId'], 's1');
      expect(c.isComplete, isTrue);
    });

    test('supplier ko jazzcash payment', () {
      final c = parseAssistantCommand(
        'supplier Ahmed ko 50000 rupay jazzcash diye',
        suppliers: suppliers,
      );
      expect(c.intent, AssistantIntent.supplierPayment);
      expect(c.amount, 50000);
      expect(c.payMode, 'jazzcash');
      expect(c.toEntryMap()['payMode'], 'jazzcash');
    });

    test('day close asal cash', () {
      final c = parseAssistantCommand('din band karo asal cash 25000');
      expect(c.intent, AssistantIntent.dayClose);
      expect(c.entryType, 'dayClose');
      expect(c.amount, 25000);
      expect(c.isComplete, isTrue);
    });

    test('chiller temperature aur safai', () {
      final t = parseAssistantCommand('chiller ka temperature 4 degree subah');
      expect(t.intent, AssistantIntent.chillerTemp);
      expect(t.temperatureC, 4);
      expect(t.toEntryMap()['qty'], 4);
      final clean = parseAssistantCommand('chiller saaf kar diya');
      expect(clean.intent, AssistantIntent.chillerClean);
      expect(clean.entryType, 'chillerClean');
      expect(clean.isComplete, isTrue);
    });

    test('khata payment cash mode', () {
      final c = parseAssistantCommand(
        'Ahmed se 5000 rupay cash wasool hue',
        customers: const [AssistantCustomer(id: 'c1', name: 'Ahmed')],
      );
      expect(c.intent, AssistantIntent.payment);
      expect(c.payMode, 'cash');
    });
  });
}
