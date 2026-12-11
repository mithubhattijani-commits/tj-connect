import 'store.dart';

String _kg(double v) => '${v.toStringAsFixed(1)} kg';
String _rs(double v) => 'Rs ${v.round()}';
String _rate(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// Roman Urdu text daily report (WhatsApp par bhejne ke liye).
/// Pure function: sirf [store] ke data se banti hai, kuch save nahi karti.
String buildDailyReport(DairyStore store, String date) {
  final b = StringBuffer();

  b.writeln('Mughal Dairy Milk - Daily Report');
  b.writeln('Date: $date');
  b.writeln('------------------------------');

  // Farm + chiller
  b.writeln('Farm doodh: ${_kg(store.farmTotal(date))}');
  b.writeln('Chiller mein aaya: ${_kg(store.chillerIn(date))}');
  b.writeln('Chiller se gaya: ${_kg(store.chillerOut(date))}');
  b.writeln('Chiller balance: ${_kg(store.chillerBalance(date))}');
  b.writeln('');

  // Shops
  for (final shop in [1, 2]) {
    b.writeln('Shop $shop:');
    b.writeln('  Aaya: ${_kg(store.shopReceived(date, shop))}');
    b.writeln('  Sale: ${_kg(store.shopSoldQty(date, shop))}');
    b.writeln('  Bacha: ${_kg(store.shopRemaining(date, shop))}');
    b.writeln('  Sale raqam: ${_rs(store.shopSaleAmount(date, shop))}');
  }
  b.writeln('');

  // Dahi
  b.writeln('Dahi:');
  b.writeln(
    '  Bani: ${_kg(store.dahiMade(date))}'
    ' (doodh laga: ${_kg(store.dahiMilkUsed(date))})',
  );
  b.writeln('  Biki: ${_kg(store.dahiSoldQty(date))}');
  b.writeln('  Bachi: ${_kg(store.dahiRemaining(date))}');
  b.writeln('');

  // Rate-wise sale breakdown
  b.writeln('Rate-wise sale:');
  final rates = store.rateBreakdown(date);
  if (rates.isEmpty) {
    b.writeln('  Koi sale nahi');
  } else {
    final sorted = rates.keys.toList()..sort();
    for (final rate in sorted) {
      final v = rates[rate]!;
      b.writeln('  Rs ${_rate(rate)} par: ${_kg(v[0])} = ${_rs(v[1])}');
    }
  }
  b.writeln('');

  // Khata / cash / udhaar
  final khata = store.khataSaleAmount(date);
  final payment = store.paymentsReceived(date);
  b.writeln('Khata sale: ${_kg(store.khataSaleQty(date))} = ${_rs(khata)}');
  b.writeln('Cash wasool (shop sale): ${_rs(store.cashSaleAmount(date))}');
  b.writeln('Payment wasool: ${_rs(payment)}');
  b.writeln('Kul cash wasool: ${_rs(store.totalCashReceived(date))}');
  b.writeln('Aaj ka udhaar (khata - payment wasool): ${_rs(khata - payment)}');
  b.writeln('Total baqaya: ${_rs(store.totalDues(date))}');
  b.writeln('');

  // Kharcha + wastage
  b.writeln('Kharcha: ${_rs(store.expenses(date))}');
  b.writeln('Wastage: ${_kg(store.wastageQty(date))}');

  return b.toString().trimRight();
}
