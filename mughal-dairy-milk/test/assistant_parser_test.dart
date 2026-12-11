import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/assistant_parser.dart';

void main() {
  const customers = [
    AssistantCustomer(id: 'c1', name: 'Ahmed Raza', rate: 170),
    AssistantCustomer(id: 'c2', name: 'Muhammad Iqbal', rate: 165),
    AssistantCustomer(id: 'c3', name: 'Ali Hassan', rate: 180),
    AssistantCustomer(id: 'c4', name: 'Ali Raza', rate: 160),
    AssistantCustomer(id: 'c5', name: 'حاجی بشیر', rate: 180),
  ];

  AssistantCommand parse(String text, {double defaultRate = 180}) =>
      parseAssistantCommand(
        text,
        customers: customers,
        defaultRate: defaultRate,
      );

  group('farm milk', () {
    test('roman urdu farm doodh session ke sath', () {
      final c = parse('farm se subah 50 kilo doodh nikla');
      expect(c.intent, AssistantIntent.farmMilk);
      expect(c.entryType, 'farm');
      expect(c.qtyKg, 50);
      expect(c.session, AssistantSession.subah);
      expect(c.isComplete, isTrue);
    });

    test('urdu script + urdu numerals', () {
      final c = parse('فارم سے شام ۴۵ کلو دودھ نکلا');
      expect(c.intent, AssistantIntent.farmMilk);
      expect(c.qtyKg, 45);
      expect(c.session, AssistantSession.shaam);
    });

    test('number words mein miqdar', () {
      final c = parse('bhainson se pachaas kilo doodh aaya');
      expect(c.intent, AssistantIntent.farmMilk);
      expect(c.qtyKg, 50);
    });

    test('dedh / dhai / point wali miqdar', () {
      expect(parse('farm se dedh kilo doodh').qtyKg, 1.5);
      expect(parse('farm se dhai kilo doodh').qtyKg, 2.5);
      expect(parse('farm se 2 point 5 kilo doodh').qtyKg, 2.5);
      expect(parse('farm se do point paanch kilo doodh').qtyKg, 2.5);
      expect(parse('farm se 2 kilo 500 gram doodh').qtyKg, 2.5);
    });
  });

  group('chiller in/out', () {
    test('chiller in subah', () {
      final c = parse('chiller mein subah 40 kilo doodh dala');
      expect(c.intent, AssistantIntent.chillerIn);
      expect(c.entryType, 'chillerIn');
      expect(c.qtyKg, 40);
      expect(c.session, AssistantSession.subah);
      expect(c.isComplete, isTrue);
    });

    test('chiller out dopahar shop 2 ko bheja', () {
      final c = parse('chiller se dopahar 25 kilo shop 2 ko bheja');
      expect(c.intent, AssistantIntent.chillerOut);
      expect(c.qtyKg, 25);
      expect(c.session, AssistantSession.dopahar);
      expect(c.shop, 2);
      expect(c.dest, 'shop2');
    });

    test('chiller out shaam urdu script', () {
      final c = parse('چلر سے شام ۲۰ کلو نکالا');
      expect(c.intent, AssistantIntent.chillerOut);
      expect(c.qtyKg, 20);
      expect(c.session, AssistantSession.shaam);
    });

    test('session na ho to missing session', () {
      final c = parse('chiller mein 40 kilo dala');
      expect(c.intent, AssistantIntent.chillerIn);
      expect(c.missingFields, contains('session'));
      expect(c.isComplete, isFalse);
    });

    test('direction na ho to poochna parega', () {
      final c = parse('chiller 40 kilo subah');
      expect(c.intent, AssistantIntent.unknown);
      expect(c.missingFields, contains('chillerDirection'));
    });

    test('kharab doodh wastage dest', () {
      final c = parse('chiller se shaam 3 kilo kharab nikala');
      expect(c.intent, AssistantIntent.chillerOut);
      expect(c.dest, 'wastage');
    });
  });

  group('shop sale', () {
    test('shop 1 sale rate ke sath', () {
      final c = parse('shop 1 par 20 kilo doodh 180 rate becha');
      expect(c.intent, AssistantIntent.shopSale);
      expect(c.entryType, 'shopSale');
      expect(c.shop, 1);
      expect(c.qtyKg, 20);
      expect(c.rate, 180);
      expect(c.rateAssumed, isFalse);
      expect(c.totalAmount, 3600);
      expect(c.isComplete, isTrue);
    });

    test('shop2 chipka hua + rate words mein', () {
      final c = parse('shop2 par bees kilo aik sau assi rate becha');
      expect(c.intent, AssistantIntent.shopSale);
      expect(c.shop, 2);
      expect(c.qtyKg, 20);
      expect(c.rate, 180);
    });

    test('doosri dukaan + 200 rate', () {
      final c = parse('doosri dukaan par 10 kilo 200 rate farokht');
      expect(c.shop, 2);
      expect(c.rate, 200);
      expect(c.totalAmount, 2000);
    });

    test('rate na ho to default rate, assumed flag ke sath', () {
      final c = parse('shop 1 par 20 kilo becha');
      expect(c.rate, 180);
      expect(c.rateAssumed, isTrue);
      expect(c.confirmation.summary, contains('khud lagaya'));
    });

    test('defaultRate 0 ho to rate missing', () {
      final c = parse('shop 1 par 20 kilo becha', defaultRate: 0);
      expect(c.rate, isNull);
      expect(c.missingFields, contains('rate'));
    });

    test('total bola jaye to rate nikal aata hai', () {
      final c = parse('shop 1 par 20 kilo becha 3400 rupay mile');
      expect(c.qtyKg, 20);
      expect(c.amount, 3400);
      expect(c.rate, 170);
      expect(c.totalAmount, 3400);
    });

    test('ajeeb rate par warning', () {
      final c = parse('shop 1 par 20 kilo 175 rate becha');
      expect(c.rate, 175);
      expect(c.warnings, isNotEmpty);
    });

    test('bina shop/customer sale unknown', () {
      final c = parse('20 kilo doodh 180 rate becha');
      expect(c.intent, AssistantIntent.unknown);
      expect(c.missingFields, contains('shopYaCustomer'));
    });
  });

  group('khata customer fuzzy', () {
    test('pehla naam + customer ka apna rate', () {
      final c = parse('Ahmed ko 5 kilo doodh diya khata');
      expect(c.intent, AssistantIntent.khataSale);
      expect(c.entryType, 'khataSale');
      expect(c.customerId, 'c1');
      expect(c.qtyKg, 5);
      expect(c.rate, 170); // Ahmed ka rate
      expect(c.rateAssumed, isTrue);
      expect(c.totalAmount, 850);
    });

    test('bola gaya rate customer rate par bhari', () {
      final c = parse('Ahmed Raza ko 5 kilo 160 rate udhaar diya');
      expect(c.customerId, 'c1');
      expect(c.rate, 160);
      expect(c.rateAssumed, isFalse);
    });

    test('ghalat spelling fuzzy match', () {
      final c = parse('Ahmd ko 5 kilo doodh khata');
      expect(c.customerId, 'c1');
      expect(c.customerMatchScore, greaterThan(0.6));
    });

    test('urdu script command, roman naam wala customer', () {
      final c = parse('احمد کو ۵ کلو دودھ کھاتہ دیا');
      expect(c.intent, AssistantIntent.khataSale);
      expect(c.customerId, 'c1');
      expect(c.qtyKg, 5);
    });

    test('urdu naam wala customer roman command se', () {
      final c = parse('Haji Bashir ko 4 kilo doodh khata');
      expect(c.customerId, 'c5');
      expect(c.qtyKg, 4);
    });

    test('ambiguous naam: customer nahi lagta, candidates milte hain', () {
      final c = parse('Ali ko 5 kilo doodh khata');
      expect(c.intent, AssistantIntent.khataSale);
      expect(c.customerId, isNull);
      expect(c.customerCandidates.length, greaterThanOrEqualTo(2));
      expect(c.missingFields, contains('customer'));
      expect(c.confirmation.summary, contains('konsa'));
    });

    test('rate words: aik sau painsath = 165', () {
      final c = parse('Iqbal ko 10 kilo aik sau painsath rate khata');
      expect(c.customerId, 'c2');
      expect(c.rate, 165);
    });
  });

  group('dahi', () {
    test('dahi banai doodh istemal ke sath', () {
      final c = parse('10 kilo doodh se 8 kilo dahi banai');
      expect(c.intent, AssistantIntent.dahiMade);
      expect(c.entryType, 'dahiMade');
      expect(c.qtyKg, 8);
      expect(c.milkUsedKg, 10);
      expect(c.isComplete, isTrue);
    });

    test('urdu script dahi banai', () {
      final c = parse('۸ کلو دہی بنائی');
      expect(c.intent, AssistantIntent.dahiMade);
      expect(c.qtyKg, 8);
    });

    test('shop par dahi sale', () {
      final c = parse('shop 1 par 6 kilo dahi 200 rate bechi');
      expect(c.intent, AssistantIntent.dahiSale);
      expect(c.shop, 1);
      expect(c.qtyKg, 6);
      expect(c.rate, 200);
      expect(c.totalAmount, 1200);
    });

    test('customer ko dahi sale', () {
      final c = parse('Ahmed ko 2 kilo dahi bechi');
      expect(c.intent, AssistantIntent.dahiSale);
      expect(c.customerId, 'c1');
      expect(c.qtyKg, 2);
    });
  });

  group('payment aur expense', () {
    test('payment wasool digits mein', () {
      final c = parse('Ahmed se 5000 rupay wasool hue');
      expect(c.intent, AssistantIntent.payment);
      expect(c.entryType, 'payment');
      expect(c.customerId, 'c1');
      expect(c.amount, 5000);
      expect(c.isComplete, isTrue);
    });

    test('payment amount words mein: paanch hazaar', () {
      final c = parse('Iqbal ne paanch hazaar rupay diye');
      expect(c.intent, AssistantIntent.payment);
      expect(c.customerId, 'c2');
      expect(c.amount, 5000);
    });

    test('expense note ke sath', () {
      final c = parse('petrol par 2000 rupay kharcha');
      expect(c.intent, AssistantIntent.expense);
      expect(c.entryType, 'expense');
      expect(c.amount, 2000);
      expect(c.note, contains('petrol'));
      expect(c.isComplete, isTrue);
    });

    test('expense 200 rupay rate nahi samjha jata', () {
      final c = parse('200 rupay ka kharcha hua');
      expect(c.intent, AssistantIntent.expense);
      expect(c.amount, 200);
      expect(c.rate, isNull);
    });

    test('urdu script kharcha', () {
      final c = parse('ڈیزل پر ۱۵۰۰ روپے خرچہ');
      expect(c.intent, AssistantIntent.expense);
      expect(c.amount, 1500);
    });
  });

  group('report intent', () {
    test('7 din report', () {
      final c = parse('pichle 7 din ki report dikhao');
      expect(c.intent, AssistantIntent.report);
      expect(c.reportDays, 7);
      expect(c.entryType, isNull);
      expect(c.isComplete, isTrue);
      expect(c.confirmation.requiresConfirmation, isFalse);
    });

    test('das din hisab words mein', () {
      final c = parse('das din ka hisab batao');
      expect(c.intent, AssistantIntent.report);
      expect(c.reportDays, 10);
    });

    test('urdu script das din report', () {
      final c = parse('دس دن کی رپورٹ دکھاؤ');
      expect(c.intent, AssistantIntent.report);
      expect(c.reportDays, 10);
    });

    test('aik hafta = 7 din', () {
      final c = parse('aik hafta ki report');
      expect(c.intent, AssistantIntent.report);
      expect(c.reportDays, 7);
    });

    test('din na hon to missing days', () {
      final c = parse('report dikhao');
      expect(c.intent, AssistantIntent.report);
      expect(c.missingFields, contains('days'));
    });
  });

  group('confirmation summary', () {
    test('shop sale confirmation lines', () {
      final c = parse('shop 1 par 20 kilo 180 rate becha');
      final conf = c.confirmation;
      expect(conf.title, 'Shop sale');
      expect(conf.requiresConfirmation, isTrue);
      expect(conf.isComplete, isTrue);
      expect(conf.summary, contains('Shop: 1'));
      expect(conf.summary, contains('Miqdar: 20 kg'));
      expect(conf.summary, contains('Rate: Rs 180/kg'));
      expect(conf.summary, contains('Raqam: Rs 3600'));
      expect(conf.confirmLabel, isNotEmpty);
    });

    test('adhuri command confirmation mein missing batata hai', () {
      final c = parse('chiller mein dala');
      expect(c.confirmation.isComplete, isFalse);
      expect(c.confirmation.summary, contains('Abhi chahiye'));
      expect(c.confirmation.summary, contains('miqdar'));
    });

    test('toEntryMap store fields deta hai', () {
      final c = parse('chiller se shaam 25 kilo shop 2 ko bheja');
      final m = c.toEntryMap();
      expect(m['type'], 'chillerOut');
      expect(m['qty'], 25);
      expect(m['shop'], 2);
      expect(m['dest'], 'shop2');
      expect(m['session'], 'shaam');
    });

    test('kal ka din dateOffset -1', () {
      final c = parse('kal farm se 40 kilo doodh nikla');
      expect(c.dateOffsetDays, -1);
      expect(c.confirmation.summary, contains('Kal'));
    });

    test('bilkul ajnabi command unknown', () {
      final c = parse('mausam kaisa hai');
      expect(c.intent, AssistantIntent.unknown);
      expect(c.isComplete, isFalse);
      expect(c.confirmation.requiresConfirmation, isFalse);
    });
  });
}
