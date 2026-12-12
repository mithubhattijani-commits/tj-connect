import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/report.dart';
import 'package:mughal_dairy_milk/store.dart';

void main() {
  test('buildDailyReport totals sahi deta hai', () {
    const prev = '2026-12-10';
    const date = '2026-12-11';
    var n = 0;
    DairyEntry e(
      String d,
      String type, {
      double qty = 0,
      double rate = 0,
      double amount = 0,
      int? shop,
      String? customerId,
      String? dest,
      double milkUsed = 0,
    }) => DairyEntry(
      id: 'e${n++}',
      date: d,
      type: type,
      qty: qty,
      rate: rate,
      amount: amount,
      shop: shop,
      customerId: customerId,
      dest: dest,
      milkUsed: milkUsed,
    );

    final store = DairyStore()
      ..customers = [
        Customer(id: 'c1', name: 'Ali', openingBalance: 1000),
        Customer(id: 'c2', name: 'Bilal', openingBalance: 500),
      ]
      ..entries = [
        // Pichhla din (cumulative balance/bacha/baqaya ke liye)
        e(prev, EType.chillerIn, qty: 50),
        e(prev, EType.chillerOut, qty: 20, dest: 'shop1'),
        e(prev, EType.shopSale, qty: 5, rate: 180, shop: 1),
        e(prev, EType.dahiMade, qty: 10, milkUsed: 12),
        e(prev, EType.khataSale, qty: 10, rate: 180, customerId: 'c1'),
        e(prev, EType.payment, amount: 800, customerId: 'c1'),
        // Aaj
        e(date, EType.farm, qty: 70),
        e(date, EType.farm, qty: 50),
        e(date, EType.chillerIn, qty: 110),
        e(date, EType.chillerOut, qty: 40, dest: 'shop1'),
        e(date, EType.chillerOut, qty: 30, dest: 'shop2'),
        e(date, EType.chillerOut, qty: 10, dest: 'khata'),
        e(date, EType.chillerOut, qty: 15, dest: 'dahi'),
        e(date, EType.shopSale, qty: 20, rate: 180, shop: 1),
        e(date, EType.shopSale, qty: 10, rate: 200, shop: 1),
        e(date, EType.shopSale, qty: 15, rate: 165, shop: 2),
        e(date, EType.shopSale, qty: 10, rate: 170, shop: 2),
        e(date, EType.dahiMade, qty: 20, milkUsed: 24),
        e(date, EType.dahiSale, qty: 5, rate: 200, shop: 1),
        e(date, EType.dahiSale, qty: 5, rate: 200, customerId: 'c2'),
        e(date, EType.khataSale, qty: 10, rate: 180, customerId: 'c1'),
        e(date, EType.payment, amount: 1500, customerId: 'c1'),
        e(date, EType.payment, amount: 500, customerId: 'c2'),
        e(date, EType.expense, amount: 700),
        e(date, EType.expense, amount: 300),
        e(date, EType.wastage, qty: 2, shop: 1),
        e(date, EType.wastage, qty: 1.5),
      ];

    final r = buildDailyReport(store, date);

    expect(r, contains('Date: 2026-12-11'));
    expect(r, contains('Farm Milk / فارم دودھ: 120.0 kg'));
    expect(r, contains('Chiller In / چلر میں آیا: 110.0 kg'));
    expect(r, contains('Chiller Out / چلر سے گیا: 95.0 kg'));
    // (50+110) - (20+95) = 45
    expect(r, contains('Chiller Balance / چلر بیلنس: 45.0 kg'));

    // Shop 1: aaya 40, sale 30, bacha (20+40)-(5+30)-2 wastage = 23,
    // raqam 3600+2000 + dahi 1000 = 6600
    expect(
      r,
      contains(
        'Shop:\n  Received / آیا: 40.0 kg (Morning 0.0 kg, Afternoon 0.0 kg, Evening 0.0 kg)\n'
        '  Sold / سیل: 30.0 kg\n    Rs 180: 20.0 kg = Rs 3600\n    Rs 200: 10.0 kg = Rs 2000\n  Remaining / بچا: 23.0 kg\n  Sale Amount / سیل رقم: Rs 6600',
      ),
    );
    // Shop 2: aaya 30, sale 25, bacha 5, raqam 2475+1700 = 4175
    expect(
      r,
      contains(
        'Shop2 purana/history:\n  Received / آیا: 30.0 kg (Morning 0.0 kg, Afternoon 0.0 kg, Evening 0.0 kg)\n'
        '  Sold / سیل: 25.0 kg\n    Rs 165: 15.0 kg = Rs 2475\n    Rs 170: 10.0 kg = Rs 1700\n'
        '  Remaining / بچا: 5.0 kg\n  Sale Amount / سیل رقم: Rs 4175',
      ),
    );

    // Dahi: bani 20, biki 10, bachi (10+20)-10 = 20
    expect(r, contains('Made / بنی: 20.0 kg (milk used: 24.0 kg)'));
    expect(r, contains('Sold / بکی: 10.0 kg'));
    expect(r, contains('Remaining / بچی: 20.0 kg'));

    // Rate-wise
    expect(r, contains('Rs 165 rate: 15.0 kg = Rs 2475'));
    expect(r, contains('Rs 170 rate: 10.0 kg = Rs 1700'));
    expect(r, contains('Rs 180 rate: 30.0 kg = Rs 5400'));
    expect(r, contains('Rs 200 rate: 20.0 kg = Rs 4000'));

    // Khata 1800 + dahi khata 1000 = 2800; cash 9775 + dahi shop 1000
    expect(r, contains('Khata Sale / کھاتہ سیل: 10.0 kg = Rs 2800'));
    expect(r, contains('Cash Received (Shop Sale) / کیش وصول: Rs 10775'));
    expect(r, contains('Payments Received / ادائیگی وصول: Rs 2000'));
    expect(r, contains('Total Cash Received / کل کیش وصول: Rs 12775'));
    expect(r, contains('Today Credit (Udhaar) / آج کا ادھار: Rs 800'));
    // c1: 1000+1800-800+1800-1500=2300, c2: 500+1000-500=1000
    expect(r, contains('Total Balance Due / کل بقایا: Rs 3300'));

    expect(
      r,
      contains(
        'Chiller Out To / چلر سے گیا: Shop 40.0 kg, Shop2 purana/history 30.0 kg, '
        'Khata 10.0 kg, Dahi 15.0 kg',
      ),
    );
    expect(r, contains('Sale Amount / سیل رقم: Rs 2000'));
    expect(
      r,
      contains(
        'Ali: milk 10.0 kg, yogurt 0.0 kg, amount Rs 1800, '
        'paid Rs 1500, balance Rs 2300',
      ),
    );
    expect(
      r,
      contains(
        'Bilal: milk 0.0 kg, yogurt 5.0 kg, amount Rs 1000, '
        'paid Rs 500, balance Rs 1000',
      ),
    );
    // Kul sale = cash sale 10775 + khata 2800
    expect(r, contains('Total Sale / Earning / کل سیل آمدنی: Rs 13575'));
    expect(r, contains('Total Cash Received / کل کیش وصول: Rs 12775'));
    expect(r, contains('Expenses / خرچے: Rs 1000'));
    expect(r, contains('Cash After Expenses / خرچے کے بعد کیش: Rs 11775'));
    expect(r, contains('Wastage: 3.5 kg'));
  });

  test('khaali din par report zero deti hai', () {
    final r = buildDailyReport(DairyStore(), '2026-12-11');
    expect(r, contains('Farm Milk / فارم دودھ: 0.0 kg'));
    expect(r, contains('No sale / کوئی سیل نہیں'));
    expect(r, contains('Total Balance Due / کل بقایا: Rs 0'));
  });
}
