import 'store.dart';

String _kg(double v) => '${v.toStringAsFixed(1)} kg';
String _rs(double v) => 'Rs ${v.round()}';
String _rate(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// Roman Urdu text daily report (WhatsApp par bhejne ke liye).
/// Pure function: sirf [store] ke data se banti hai, kuch save nahi karti.
String buildDailyReport(DairyStore store, String date) {
  final b = StringBuffer();

  b.writeln('Mughal Dairy Milk - Daily Report / روزانہ رپورٹ');
  b.writeln('Date: $date');
  b.writeln('------------------------------');

  // Farm + chiller
  b.writeln('Farm Milk / فارم دودھ: ${_kg(store.farmTotal(date))}');
  b.writeln('Chiller In / چلر میں آیا: ${_kg(store.chillerIn(date))}');
  b.writeln('Chiller Out / چلر سے گیا: ${_kg(store.chillerOut(date))}');
  b.writeln('Chiller Balance / چلر بیلنس: ${_kg(store.chillerBalance(date))}');
  b.writeln(
    'Chiller IN: Morning ${_kg(store.chillerInSession(date, 'subah'))}, '
    'Afternoon ${_kg(store.chillerInSession(date, 'dopahar'))}, '
    'Evening ${_kg(store.chillerInSession(date, 'shaam'))}',
  );
  b.writeln(
    'Chiller OUT: Morning ${_kg(store.chillerOutSession(date, 'subah'))}, '
    'Afternoon ${_kg(store.chillerOutSession(date, 'dopahar'))}, '
    'Evening ${_kg(store.chillerOutSession(date, 'shaam'))}',
  );
  double outTo(String dest) => store
      .onDate(date)
      .where((e) => e.type == EType.chillerOut && e.dest == dest)
      .fold(0.0, (a, e) => a + e.qty);
  b.writeln(
    'Chiller Out To / چلر سے گیا: Shop ${_kg(outTo('shop1'))}, '
    '${outTo('shop2') > 0 ? 'Shop2 purana/history ${_kg(outTo('shop2'))}, ' : ''}Khata ${_kg(outTo('khata'))}, '
    'Dahi ${_kg(outTo('dahi'))}',
  );
  b.writeln('');

  // Shops
  for (final shop in [
    1,
    if (store.shopReceived(date, 2) > 0 || store.shopSaleAmount(date, 2) > 0) 2,
  ]) {
    b.writeln(shop == 1 ? 'Shop:' : 'Shop2 purana/history:');
    b.writeln(
      '  Received / آیا: ${_kg(store.shopReceived(date, shop))} '
      '(Morning ${_kg(store.shopReceivedSession(date, shop, 'subah'))}, '
      'Afternoon ${_kg(store.shopReceivedSession(date, shop, 'dopahar'))}, '
      'Evening ${_kg(store.shopReceivedSession(date, shop, 'shaam'))})',
    );
    b.writeln('  Sold / سیل: ${_kg(store.shopSoldQty(date, shop))}');
    final sr = store.shopRateBreakdown(date, shop);
    for (final r in [165.0, 170.0, 180.0, 200.0]) {
      if ((sr[r]?[0] ?? 0) > 0) {
        b.writeln('    Rs ${_rate(r)}: ${_kg(sr[r]![0])} = ${_rs(sr[r]![1])}');
      }
    }
    b.writeln('  Remaining / بچا: ${_kg(store.shopRemaining(date, shop))}');
    b.writeln(
      '  Sale Amount / سیل رقم: ${_rs(store.shopSaleAmount(date, shop))}',
    );
    b.writeln(
      '  Expenses / خرچے: ${_rs(store.expensesFor(date, dest: 'shop$shop'))}',
    );
  }
  b.writeln('');

  // Dahi
  b.writeln('Yogurt (Dahi) / دہی:');
  b.writeln(
    '  Made / بنی: ${_kg(store.dahiMade(date))}'
    ' (milk used: ${_kg(store.dahiMilkUsed(date))})',
  );
  b.writeln('  Sold / بکی: ${_kg(store.dahiSoldQty(date))}');
  final dahiSaleAmount = store
      .onDate(date)
      .where((e) => e.type == EType.dahiSale)
      .fold(0.0, (a, e) => a + e.total);
  b.writeln('  Sale Amount / سیل رقم: ${_rs(dahiSaleAmount)}');
  b.writeln('  Remaining / بچی: ${_kg(store.dahiRemaining(date))}');
  b.writeln('');

  // Rate-wise sale breakdown
  b.writeln('Rate-wise Sale / ریٹ کے حساب سے سیل:');
  final rates = store.rateBreakdown(date);
  if (rates.isEmpty) {
    b.writeln('  No sale / کوئی سیل نہیں');
  } else {
    final sorted = rates.keys.toList()..sort();
    for (final rate in sorted) {
      final v = rates[rate]!;
      b.writeln('  Rs ${_rate(rate)} rate: ${_kg(v[0])} = ${_rs(v[1])}');
    }
  }
  b.writeln('');

  // Khata / cash / udhaar
  final khata = store.khataSaleAmount(date);
  final payment = store.paymentsReceived(date);
  b.writeln(
    'Khata Sale / کھاتہ سیل: ${_kg(store.khataSaleQty(date))} = ${_rs(khata)}',
  );
  b.writeln(
    'Cash Received (Shop Sale) / کیش وصول: ${_rs(store.cashSaleAmount(date))}',
  );
  b.writeln('Payments Received / ادائیگی وصول: ${_rs(payment)}');
  b.writeln(
    'Total Cash Received / کل کیش وصول: ${_rs(store.totalCashReceived(date))}',
  );
  b.writeln('Today Credit (Udhaar) / آج کا ادھار: ${_rs(khata - payment)}');
  b.writeln('Total Balance Due / کل بقایا: ${_rs(store.totalDues(date))}');
  b.writeln('');

  // Har khata ki aaj ki detail
  b.writeln('Khata Detail / کھاتہ تفصیل:');
  var anyKhata = false;
  for (final c in store.customers) {
    final todays = store
        .onDate(date)
        .where((e) => e.customerId == c.id)
        .toList();
    if (todays.isEmpty) continue;
    anyKhata = true;
    double qtyOf(String type) =>
        todays.where((e) => e.type == type).fold(0.0, (a, e) => a + e.qty);
    final amount = todays
        .where((e) => e.type == EType.khataSale || e.type == EType.dahiSale)
        .fold(0.0, (a, e) => a + e.total);
    final paid = todays
        .where((e) => e.type == EType.payment)
        .fold(0.0, (a, e) => a + e.total);
    b.writeln(
      '  ${c.name}: milk ${_kg(qtyOf(EType.khataSale))}, '
      'yogurt ${_kg(qtyOf(EType.dahiSale))}, amount ${_rs(amount)}, '
      'paid ${_rs(paid)}, balance ${_rs(store.customerBalance(c.id, date))}',
    );
  }
  if (!anyKhata) b.writeln('  No khata entry today / آج کوئی کھاتہ انٹری نہیں');
  b.writeln('');

  // Din ki kul earning / cash
  final totalSale = store.cashSaleAmount(date) + khata;
  b.writeln('Total Sale / Earning / کل سیل آمدنی: ${_rs(totalSale)}');
  b.writeln(
    'Total Cash Received / کل کیش وصول: ${_rs(store.totalCashReceived(date))}',
  );

  // Kharcha detail note+time, profit, cash closing
  b.writeln(
    'Expenses / خرچے: ${_rs(store.expenses(date))} '
    '(Farm ${_rs(store.expensesFor(date, dest: 'farm'))}, '
    'Shop ${_rs(store.expensesFor(date, dest: 'shop1'))}, '
    '${store.expensesFor(date, dest: 'shop2') > 0 ? 'Shop2 purana/history ${_rs(store.expensesFor(date, dest: 'shop2'))}, ' : ''}'
    'General ${_rs(store.expensesFor(date, dest: 'general'))})',
  );
  for (final e in store.expenseEntries(date)) {
    final time = e.createdAt.length >= 16 ? e.createdAt.substring(11, 16) : '';
    b.writeln('  [${e.dest ?? 'general'} $time] ${e.note}: ${_rs(e.total)}');
  }
  b.writeln('Profit / منافع: ${_rs(store.profit(date))}');
  b.writeln(
    'Cost per kg / فی کلو لاگت: Rs ${store.costPerKg(date).toStringAsFixed(1)}',
  );
  b.writeln('Cash Closing / کیش بند: ${_rs(store.cashClosing(date))}');
  if (store.milkDifference(date).abs() > 0.5) {
    b.writeln('Milk Difference / دودھ فرق: ${_kg(store.milkDifference(date))}');
  }
  b.writeln(
    'Cash After Expenses / خرچے کے بعد کیش: '
    '${_rs(store.totalCashReceived(date) - store.expenses(date))}',
  );
  b.writeln('Wastage: ${_kg(store.wastageQty(date))}');
  b.writeln(
    'Wanda Stock / ونڈا سٹاک: ${_kg(store.wandaStock(date))} (in ${_kg(store.wandaInQty(date))}, used ${_kg(store.wandaOutQty(date))})${store.wandaLow(date) ? ' LOW ALERT / کم الرٹ' : ''}',
  );
  final month = date.substring(0, 7);
  for (final m in store.staff) {
    b.writeln(
      'Staff ${m.name}: present ${store.staffPresentDays(m.id, month)} din, earned ${_rs(store.staffEarned(m.id, month))}, advance ${_rs(store.staffAdvanceTotal(m.id, month))}, paid ${_rs(store.staffPaid(m.id, month))}, balance ${_rs(store.staffBalance(m.id, month))}',
    );
  }

  return b.toString().trimRight();
}

/// Har 3 din baad chiller clear + hisab alert report.
String buildChillerThreeDayReport(DairyStore store, String today) {
  final from = store.chillerPeriodStart(today);
  final b = StringBuffer()
    ..writeln(
      'ALERT: Chiller Clear + Account Due / الرٹ: چلر صاف اور حساب لازم',
    )
    ..writeln('Mughal Dairy Milk')
    ..writeln('Period / مدت: $from to $today')
    ..writeln('------------------------------')
    ..writeln(
      'Chiller In / چلر میں آیا: ${_kg(store.rangeQty(from, today, EType.chillerIn))}',
    )
    ..writeln(
      'Chiller Out / چلر سے گیا: ${_kg(store.rangeQty(from, today, EType.chillerOut))}',
    )
    ..writeln(
      'Chiller Balance / چلر بیلنس: ${_kg(store.chillerBalance(today))}',
    )
    ..writeln('Total Sale / کل سیل: ${_rs(store.rangeSaleAmount(from, today))}')
    ..writeln('Credit (Udhaar) / ادھار: ${_rs(store.rangeUdhaar(from, today))}')
    ..writeln(
      'Today chiller must be cleared and account completed. / '
      'آج چلر صاف کر کے حساب مکمل کرنا ہے۔',
    );
  return b.toString().trimRight();
}

/// 7 ya 10 din ki report (voice assistant se bhi mangi ja sakti hai).
String buildRangeReport(DairyStore store, String today, int days) {
  final end = DateTime.tryParse(today) ?? DateTime.now();
  final from = dateKey(end.subtract(Duration(days: days - 1)));
  final b = StringBuffer()
    ..writeln('Mughal Dairy Milk - $days Days Report / $days دن رپورٹ')
    ..writeln('Period / مدت: $from to $today')
    ..writeln('------------------------------')
    ..writeln(
      'Farm Milk / فارم دودھ: ${_kg(store.rangeQty(from, today, EType.farm))}',
    )
    ..writeln(
      'Chiller In / چلر ان: ${_kg(store.rangeQty(from, today, EType.chillerIn))}',
    )
    ..writeln(
      'Chiller Out / چلر آؤٹ: ${_kg(store.rangeQty(from, today, EType.chillerOut))}',
    )
    ..writeln(
      'Chiller Balance / چلر بیلنس: ${_kg(store.chillerBalance(today))}',
    )
    ..writeln('Total Sale / کل سیل: ${_rs(store.rangeSaleAmount(from, today))}')
    ..writeln('Credit (Udhaar) / ادھار: ${_rs(store.rangeUdhaar(from, today))}')
    ..writeln('Expenses / خرچے: ${_rs(store.rangeExpenses(from, today))}')
    ..writeln('Profit / منافع: ${_rs(store.rangeProfit(from, today))}')
    ..writeln('Total Balance Due / کل بقایا: ${_rs(store.totalDues(today))}');
  return b.toString().trimRight();
}
