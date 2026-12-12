import 'dart:convert';

import 'store.dart';

/// v1.0.7 export builders — pure functions, koi file/share/IO nahi.
/// Coordinator in ka content temp file mein likh kar SharePlus se
/// share karega (WhatsApp / Drive / Excel sab ke liye).
///
/// CSV Excel-ready hai: UTF-8 BOM (Urdu naam sahi khulte hain),
/// CRLF lines, RFC-4180 quoting, numbers plain (Rs/comma nahi)
/// taake Excel mein sum ho sakein.
///
/// Naye v1.0.7 fields (payMode, refId, archived, entry updatedAt,
/// Supplier) toJson() map se parhe jate hain: purana JSON / purani
/// entries par khaali default aata hai, crash nahi hota.

/// Share karne ke liye tayyar file ka content (pure data).
class ExportFile {
  const ExportFile({
    required this.fileName,
    required this.mimeType,
    required this.content,
  });

  final String fileName;
  final String mimeType;

  /// CSV ke liye BOM samet; text ke liye saada text.
  final String content;

  List<int> get bytes => utf8.encode(content);
}

const _bom = '\uFEFF';

String _num(double v) {
  if (v == v.roundToDouble()) return '${v.round()}';
  var s = v.toStringAsFixed(3);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s;
}

/// Ek CSV cell: zaroorat par quotes, Excel formula-injection guard.
String csvCell(Object? value) {
  var s = value == null ? '' : '$value';
  // Naam/note '=' ya '@' se shuru ho to Excel formula na samjhe.
  // '+92...' phone aur '-500' number ko chhoona nahi.
  if (s.startsWith('=') || s.startsWith('@')) s = "'$s";
  if (s.contains(',') ||
      s.contains('"') ||
      s.contains('\n') ||
      s.contains('\r')) {
    s = '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String _csv(List<List<Object?>> rows) =>
    '$_bom${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';

double _entryTotal(Map<String, dynamic> j) {
  final amount = (j['amount'] as num? ?? 0).toDouble();
  if (amount != 0) return amount;
  return (j['qty'] as num? ?? 0).toDouble() *
      (j['rate'] as num? ?? 0).toDouble();
}

int _entryOrder(DairyEntry a, DairyEntry b) {
  final d = a.date.compareTo(b.date);
  if (d != 0) return d;
  final c = a.createdAt.compareTo(b.createdAt);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// Saari entries (ya [fromDate]..[toDate] range) ki CSV.
/// Shop 2 ki purani entries bhi shaamil hain — history delete nahi hoti.
String buildEntriesCsv(
  List<DairyEntry> entries, {
  String? fromDate,
  String? toDate,
  String Function(String? customerId)? customerName,
}) {
  final rows = <List<Object?>>[
    [
      'Date',
      'Type',
      'Session',
      'Shop',
      'Customer',
      'Customer Id',
      'Dest',
      'Qty (kg)',
      'Rate (Rs/kg)',
      'Amount (Rs)',
      'Milk Used (kg)',
      'Pay Mode',
      'Ref Id',
      'Note',
      'Entry Id',
      'Created At',
      'Updated At',
    ],
  ];
  final sorted = [...entries]
    ..sort(_entryOrder)
    ..removeWhere(
      (e) =>
          (fromDate != null && e.date.compareTo(fromDate) < 0) ||
          (toDate != null && e.date.compareTo(toDate) > 0),
    );
  for (final e in sorted) {
    final j = e.toJson();
    rows.add([
      e.date,
      e.type,
      e.session ?? '',
      e.shop ?? '',
      customerName?.call(e.customerId) ?? '',
      e.customerId ?? '',
      e.dest ?? '',
      _num(e.qty),
      _num(e.rate),
      _num(e.total),
      _num(e.milkUsed),
      j['payMode'] ?? '',
      j['refId'] ?? '',
      e.note,
      e.id,
      e.createdAt,
      j['updatedAt'] ?? '',
    ]);
  }
  return _csv(rows);
}

/// Customers ki CSV: rate, total doodh, total raqam, wasool, baqaya.
/// [upToDate] default aaj; archived customers bhi shaamil (column alag).
String buildCustomersCsv(DairyStore store, {String? upToDate}) {
  final upTo = upToDate ?? dateKey(DateTime.now());
  final rows = <List<Object?>>[
    [
      'Customer',
      'Phone',
      'Rate (Rs/kg)',
      'Daily Qty (kg)',
      'Opening Balance (Rs)',
      'Total Milk (kg)',
      'Total Amount (Rs)',
      'Total Paid (Rs)',
      'Balance / Baqaya (Rs)',
      'Paused',
      'Archived',
      'Customer Id',
    ],
  ];
  final customers = [...store.customers]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  for (final c in customers) {
    rows.add([
      c.name,
      c.phone,
      _num(c.rate),
      _num(c.dailyQty),
      _num(c.openingBalance),
      _num(store.customerTotalMilk(c.id, upTo)),
      _num(store.customerTotalAmount(c.id, upTo)),
      _num(store.customerTotalPaid(c.id, upTo)),
      _num(store.customerBalance(c.id, upTo)),
      c.paused ? 'yes' : 'no',
      c.toJson()['archived'] == true ? 'yes' : 'no',
      c.id,
    ]);
  }
  return _csv(rows);
}

/// Suppliers ki CSV. Supplier class store.dart mein hai; yahan JSON
/// maps lete hain taake purana data bhi chale:
///   buildSuppliersCsv(
///     store.suppliers.map((s) => s.toJson()).toList(),
///     store.entries.map((e) => e.toJson()).toList(),
///   )
/// Balance = opening + purchases - payments (supplier ko dena hai).
/// Purchase/payment entry ka refId supplier ki id hota hai (spec).
String buildSuppliersCsv(
  List<Map<String, dynamic>> suppliers,
  List<Map<String, dynamic>> entriesJson,
) {
  final rows = <List<Object?>>[
    [
      'Supplier',
      'Phone',
      'Kind',
      'Opening Balance (Rs)',
      'Total Purchase (Rs)',
      'Total Payment (Rs)',
      'Balance / Dena Hai (Rs)',
      'Archived',
      'Supplier Id',
    ],
  ];
  final sorted = [...suppliers]
    ..sort(
      (a, b) =>
          '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase()),
    );
  for (final s in sorted) {
    final id = s['id'];
    var purchase = 0.0;
    var payment = 0.0;
    for (final e in entriesJson) {
      if (e['refId'] != id) continue;
      if (e['type'] == 'supplierPurchase') purchase += _entryTotal(e);
      if (e['type'] == 'supplierPayment') payment += _entryTotal(e);
    }
    final opening = (s['openingBalance'] as num? ?? 0).toDouble();
    rows.add([
      s['name'] ?? '',
      s['phone'] ?? '',
      s['kind'] ?? 'wanda',
      _num(opening),
      _num(purchase),
      _num(payment),
      _num(opening + purchase - payment),
      s['archived'] == true ? 'yes' : 'no',
      id ?? '',
    ]);
  }
  return _csv(rows);
}

String _rs(double v) => 'Rs ${v.round()}';
String _kg(double v) => '${_num(v)} kg';

/// Customer statement (WhatsApp/text share ke liye).
/// English first, Urdu second. Har date ke andar doodh ki line aur
/// payment ki line alag alag, saath chalta baqaya (spec wala hisaab).
/// [fromDate]/[toDate] na dein to saara record.
String buildCustomerStatement(
  DairyStore store,
  Customer customer, {
  String? fromDate,
  String? toDate,
}) {
  final to = toDate ?? dateKey(DateTime.now());
  // Period se pehle ka baqaya: opening + purani entries.
  var balance = customer.openingBalance;
  if (fromDate != null) {
    final before = DateTime.tryParse(fromDate);
    if (before != null) {
      balance = store.customerBalance(
        customer.id,
        dateKey(before.subtract(const Duration(days: 1))),
      );
    }
  }
  final mine =
      store.entries
          .where(
            (e) =>
                e.customerId == customer.id &&
                (e.type == EType.khataSale ||
                    e.type == EType.dahiSale ||
                    e.type == EType.payment) &&
                (fromDate == null || e.date.compareTo(fromDate) >= 0) &&
                e.date.compareTo(to) <= 0,
          )
          .toList()
        ..sort(_entryOrder);

  final b = StringBuffer()
    ..writeln('Mughal Dairy Milk')
    ..writeln('Customer Statement / گاہک کا حساب')
    ..writeln('Customer / گاہک: ${customer.name}')
    ..writeln(
      'Rate / ریٹ: ${_rs(customer.rate)}/kg'
      '${customer.phone.isEmpty ? '' : '   Phone: ${customer.phone}'}',
    )
    ..writeln('Period / مدت: ${fromDate ?? 'start'} to $to')
    ..writeln('------------------------------')
    ..writeln('Opening Balance / پچھلا بقایا: ${_rs(balance)}');

  var totalMilk = 0.0;
  var totalAmount = 0.0;
  var totalPaid = 0.0;
  String? currentDate;
  for (final e in mine) {
    if (e.date != currentDate) {
      if (currentDate != null) {
        b.writeln('  Balance / بقایا: ${_rs(balance)}');
      }
      currentDate = e.date;
      b.writeln(e.date);
    }
    if (e.type == EType.payment) {
      balance -= e.total;
      totalPaid += e.total;
      final mode = e.toJson()['payMode'];
      b.writeln(
        '  Payment Received / وصولی: ${_rs(e.total)}'
        '${mode is String && mode.isNotEmpty ? ' ($mode)' : ''}',
      );
    } else {
      balance += e.total;
      totalAmount += e.total;
      if (e.type == EType.khataSale) totalMilk += e.qty;
      final label = e.type == EType.dahiSale ? 'Dahi / دہی' : 'Milk / دودھ';
      b.writeln('  $label: ${_kg(e.qty)} x ${_rs(e.rate)} = ${_rs(e.total)}');
    }
  }
  if (currentDate != null) {
    b.writeln('  Balance / بقایا: ${_rs(balance)}');
  }
  if (mine.isEmpty) {
    b.writeln('No entries in this period / اس مدت میں کوئی انٹری نہیں');
  }
  b
    ..writeln('------------------------------')
    ..writeln('Total Milk / کل دودھ: ${_kg(totalMilk)}')
    ..writeln('Total Amount / کل رقم: ${_rs(totalAmount)}')
    ..writeln('Total Paid / کل وصولی: ${_rs(totalPaid)}')
    ..writeln('Balance / بقایا: ${_rs(balance)}');
  return b.toString();
}

/// Supplier statement (text). Maps is liye ke Supplier purane JSON
/// mein ho hi na; coordinator store.suppliers se toJson dega.
String buildSupplierStatement(
  Map<String, dynamic> supplier,
  List<Map<String, dynamic>> entriesJson, {
  String? fromDate,
  String? toDate,
}) {
  final to = toDate ?? dateKey(DateTime.now());
  final opening = (supplier['openingBalance'] as num? ?? 0).toDouble();
  final mine =
      entriesJson
          .where(
            (e) =>
                e['refId'] == supplier['id'] &&
                (e['type'] == 'supplierPurchase' ||
                    e['type'] == 'supplierPayment'),
          )
          .toList()
        ..sort((a, b) {
          final d = '${a['date']}'.compareTo('${b['date']}');
          return d != 0
              ? d
              : '${a['createdAt'] ?? ''}'.compareTo('${b['createdAt'] ?? ''}');
        });

  var balance = opening;
  var totalPurchase = 0.0;
  var totalPayment = 0.0;
  final lines = StringBuffer();
  String? currentDate;
  for (final e in mine) {
    final date = '${e['date']}';
    final amount = _entryTotal(e);
    final isPurchase = e['type'] == 'supplierPurchase';
    if (fromDate != null && date.compareTo(fromDate) < 0) {
      balance += isPurchase ? amount : -amount; // period se pehle ka hisaab
      continue;
    }
    if (date.compareTo(to) > 0) continue;
    if (date != currentDate) {
      if (currentDate != null) {
        lines.writeln('  Balance / بقایا: ${_rs(balance)}');
      }
      currentDate = date;
      lines.writeln(date);
    }
    if (isPurchase) {
      balance += amount;
      totalPurchase += amount;
      final qty = (e['qty'] as num? ?? 0).toDouble();
      lines.writeln(
        '  Purchase / خرید: ${qty > 0 ? '${_kg(qty)} = ' : ''}${_rs(amount)}'
        '${'${e['note'] ?? ''}'.isEmpty ? '' : ' (${e['note']})'}',
      );
    } else {
      balance -= amount;
      totalPayment += amount;
      final mode = e['payMode'];
      lines.writeln(
        '  Payment / ادائیگی: ${_rs(amount)}'
        '${mode is String && mode.isNotEmpty ? ' ($mode)' : ''}',
      );
    }
  }
  if (currentDate != null) {
    lines.writeln('  Balance / بقایا: ${_rs(balance)}');
  }

  final b = StringBuffer()
    ..writeln('Mughal Dairy Milk')
    ..writeln('Supplier Statement / سپلائر کا حساب')
    ..writeln('Supplier / سپلائر: ${supplier['name'] ?? ''}')
    ..writeln('Period / مدت: ${fromDate ?? 'start'} to $to')
    ..writeln('------------------------------')
    ..writeln(
      'Opening Balance / پچھلا بقایا: '
      '${_rs(balance - totalPurchase + totalPayment)}',
    );
  if (currentDate == null) {
    b.writeln('No entries in this period / اس مدت میں کوئی انٹری نہیں');
  } else {
    b.write(lines);
  }
  b
    ..writeln('------------------------------')
    ..writeln('Total Purchase / کل خرید: ${_rs(totalPurchase)}')
    ..writeln('Total Payment / کل ادائیگی: ${_rs(totalPayment)}')
    ..writeln('Balance / بقایا (dena hai): ${_rs(balance)}');
  return b.toString();
}

// ---- Share-ready file builders (pure) ----

String _stamp([DateTime? now]) => dateKey(now ?? DateTime.now());

ExportFile entriesExportFile(
  DairyStore store, {
  String? fromDate,
  String? toDate,
}) => ExportFile(
  fileName: 'mughal-dairy-entries-${_stamp()}.csv',
  mimeType: 'text/csv',
  content: buildEntriesCsv(
    store.entries,
    fromDate: fromDate,
    toDate: toDate,
    customerName: (id) => store.customerById(id)?.name ?? '',
  ),
);

ExportFile customersExportFile(DairyStore store, {String? upToDate}) =>
    ExportFile(
      fileName: 'mughal-dairy-customers-${_stamp()}.csv',
      mimeType: 'text/csv',
      content: buildCustomersCsv(store, upToDate: upToDate),
    );

/// Coordinator: suppliersExportFile(
///   store.suppliers.map((s) => s.toJson()).toList(),
///   store.entries.map((e) => e.toJson()).toList())
ExportFile suppliersExportFile(
  List<Map<String, dynamic>> suppliers,
  List<Map<String, dynamic>> entriesJson,
) => ExportFile(
  fileName: 'mughal-dairy-suppliers-${_stamp()}.csv',
  mimeType: 'text/csv',
  content: buildSuppliersCsv(suppliers, entriesJson),
);

String _safeFilePart(String name) {
  final cleaned = name
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|,\s]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return cleaned.isEmpty ? 'customer' : cleaned;
}

ExportFile customerStatementFile(
  DairyStore store,
  Customer customer, {
  String? fromDate,
  String? toDate,
}) => ExportFile(
  fileName:
      'mughal-dairy-statement-${_safeFilePart(customer.name)}-${_stamp()}.txt',
  mimeType: 'text/plain',
  content: buildCustomerStatement(
    store,
    customer,
    fromDate: fromDate,
    toDate: toDate,
  ),
);
