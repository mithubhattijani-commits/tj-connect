import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Entry types (stored as strings).
class EType {
  static const farm = 'farm'; // bhainson se nikla doodh
  static const chillerIn = 'chillerIn';
  static const chillerOut =
      'chillerOut'; // dest: shop1/shop2/khata/dahi/wastage
  static const shopSale = 'shopSale'; // shop 1/2, rate, cash
  static const khataSale = 'khataSale'; // customer, rate, udhaar
  static const dahiMade = 'dahiMade'; // qty = dahi kg, milkUsed
  static const dahiSale = 'dahiSale'; // shop ya khata
  static const payment = 'payment'; // customer se cash wasool
  static const wastage = 'wastage'; // shop/chiller kharab
  static const expense = 'expense';
  static const wandaIn = 'wandaIn'; // wanda/feed purchase kg
  static const wandaOut = 'wandaOut'; // wanda usage kg
  static const staffAdvance = 'staffAdvance';
  static const staffSalary = 'staffSalary';
  static const attendance = 'attendance'; // dest present/half/absent
}

class DairyEntry {
  DairyEntry({
    required this.id,
    required this.date,
    required this.type,
    this.qty = 0,
    this.rate = 0,
    this.amount = 0,
    this.shop,
    this.customerId,
    this.dest,
    this.session,
    this.milkUsed = 0,
    this.note = '',
    this.createdAt = '',
  });

  final String id;
  final String date; // yyyy-MM-dd
  final String type;
  final double qty; // kg / litre
  final double rate; // Rs per kg
  final double amount; // for payment/expense; sales compute qty*rate if 0
  final int? shop; // 1 or 2
  final String? customerId;
  final String? dest;
  final String? session; // subah / dopahar / shaam
  final double milkUsed;
  final String note;
  final String createdAt; // ISO time, kharcha/entry time note

  double get total => amount != 0 ? amount : qty * rate;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'type': type,
    'qty': qty,
    'rate': rate,
    'amount': amount,
    'shop': shop,
    'customerId': customerId,
    'dest': dest,
    'session': session,
    'milkUsed': milkUsed,
    'note': note,
    'createdAt': createdAt,
  };

  factory DairyEntry.fromJson(Map<String, dynamic> j) => DairyEntry(
    id: j['id'] as String,
    date: j['date'] as String,
    type: j['type'] as String,
    qty: (j['qty'] as num? ?? 0).toDouble(),
    rate: (j['rate'] as num? ?? 0).toDouble(),
    amount: (j['amount'] as num? ?? 0).toDouble(),
    shop: j['shop'] as int?,
    customerId: j['customerId'] as String?,
    dest: j['dest'] as String?,
    session: j['session'] as String?,
    milkUsed: (j['milkUsed'] as num? ?? 0).toDouble(),
    note: j['note'] as String? ?? '',
    createdAt: j['createdAt'] as String? ?? '',
  );
}

class Customer {
  Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.rate = 180,
    this.openingBalance = 0,
    this.dailyQty = 0,
    this.paused = false,
  });
  final String id;
  final String name;
  final String phone;
  final double rate;
  final double openingBalance;
  final double dailyQty; // rozana fixed quantity
  final bool paused; // chhutti / pause

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'rate': rate,
    'openingBalance': openingBalance,
    'dailyQty': dailyQty,
    'paused': paused,
  };
  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String? ?? '',
    rate: (j['rate'] as num? ?? 180).toDouble(),
    openingBalance: (j['openingBalance'] as num? ?? 0).toDouble(),
    dailyQty: (j['dailyQty'] as num? ?? 0).toDouble(),
    paused: j['paused'] as bool? ?? false,
  );
}

class Staff {
  Staff({
    required this.id,
    required this.name,
    this.phone = '',
    this.monthlySalary = 0,
  });
  final String id;
  final String name;
  final String phone;
  final double monthlySalary;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'monthlySalary': monthlySalary,
  };
  factory Staff.fromJson(Map<String, dynamic> j) => Staff(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String? ?? '',
    monthlySalary: (j['monthlySalary'] as num? ?? 0).toDouble(),
  );
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class DairyStore extends ChangeNotifier {
  List<DairyEntry> entries = [];
  List<Customer> customers = [];
  List<Staff> staff = [];
  double wandaLowKg = 100;
  String whatsappNumber =
      '923090808180'; // pehla rabta number, settings se changeable
  String reportWhatsappNumber =
      '923085270907'; // rozana daily report isi number par jati hai
  double defaultRate = 180;
  String? lastChillerClearDate;
  double micX = -1;
  double micY = -1;
  List<String> rateHistory = [];
  bool loaded = false;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('mughal_dairy_v1');
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        entries = (j['entries'] as List? ?? [])
            .map((e) => DairyEntry.fromJson(e as Map<String, dynamic>))
            .toList();
        customers = (j['customers'] as List? ?? [])
            .map((e) => Customer.fromJson(e as Map<String, dynamic>))
            .toList();
        staff = (j['staff'] as List? ?? [])
            .map((e) => Staff.fromJson(e as Map<String, dynamic>))
            .toList();
        wandaLowKg = (j['wandaLowKg'] as num? ?? 100).toDouble();
        final wa = j['whatsappNumber'] as String?;
        if (wa != null && wa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
          whatsappNumber = wa;
        }
        final reportWa = j['reportWhatsappNumber'] as String?;
        if (reportWa != null &&
            reportWa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
          reportWhatsappNumber = reportWa;
        }
        final rate = (j['defaultRate'] as num? ?? 180).toDouble();
        if (rate > 0) defaultRate = rate;
        lastChillerClearDate = j['lastChillerClearDate'] as String?;
        micX = (j['micX'] as num? ?? -1).toDouble();
        micY = (j['micY'] as num? ?? -1).toDouble();
        rateHistory = (j['rateHistory'] as List? ?? [])
            .map((e) => '$e')
            .toList();
      }
    } catch (_) {
      // Kharab purana data app ko band na kare; khaali state se khule.
      entries = [];
      customers = [];
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _saveChain = Future.value();

  void _save() {
    notifyListeners(); // UI foran update ho, disk write baad mein
    final snapshot = jsonEncode({
      'entries': entries.map((e) => e.toJson()).toList(),
      'customers': customers.map((c) => c.toJson()).toList(),
      'staff': staff.map((c) => c.toJson()).toList(),
      'wandaLowKg': wandaLowKg,
      'whatsappNumber': whatsappNumber,
      'reportWhatsappNumber': reportWhatsappNumber,
      'defaultRate': defaultRate,
      'lastChillerClearDate': lastChillerClearDate,
      'micX': micX,
      'micY': micY,
      'rateHistory': rateHistory,
    });
    // Writes queue mein: tez entries par purana snapshot naye ko na kaate.
    _saveChain = _saveChain
        .then((_) async {
          final p = await SharedPreferences.getInstance();
          await p.setString('mughal_dairy_v1', snapshot);
        })
        .catchError((_) {});
  }

  void addEntry(DairyEntry e) {
    entries.add(e);
    _save();
  }

  void deleteEntry(String id) {
    entries.removeWhere((e) => e.id == id);
    _save();
  }

  void addCustomer(Customer c) {
    customers.add(c);
    _save();
  }

  void deleteCustomer(String id) {
    customers.removeWhere((c) => c.id == id);
    _save();
  }

  void setWhatsapp(String n) {
    if (n.replaceAll(RegExp(r'[^0-9]'), '').length < 10) return;
    whatsappNumber = n;
    _save();
  }

  void setReportWhatsapp(String n) {
    if (n.replaceAll(RegExp(r'[^0-9]'), '').length < 10) return;
    reportWhatsappNumber = n;
    _save();
  }

  void setDefaultRate(double r) {
    if (r > 0) {
      defaultRate = r;
      _save();
    }
  }

  Customer? customerById(String? id) {
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<DairyEntry> onDate(String date) =>
      entries.where((e) => e.date == date).toList();
  List<DairyEntry> upTo(String date) =>
      entries.where((e) => e.date.compareTo(date) <= 0).toList();

  double _sum(Iterable<DairyEntry> es, double Function(DairyEntry) f) =>
      es.fold(0.0, (a, e) => a + f(e));

  // ---- Daily figures ----
  double farmTotal(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.farm), (e) => e.qty);
  double chillerIn(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.chillerIn), (e) => e.qty);
  double chillerOut(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.chillerOut), (e) => e.qty);
  double chillerInSession(String d, String session) => _sum(
    onDate(d).where((e) => e.type == EType.chillerIn && e.session == session),
    (e) => e.qty,
  );
  double chillerOutSession(String d, String session) => _sum(
    onDate(d).where((e) => e.type == EType.chillerOut && e.session == session),
    (e) => e.qty,
  );
  double chillerBalance(String d) =>
      _sum(upTo(d).where((e) => e.type == EType.chillerIn), (e) => e.qty) -
      _sum(upTo(d).where((e) => e.type == EType.chillerOut), (e) => e.qty);

  double shopReceived(String d, int shop) => _sum(
    onDate(d).where((e) => e.type == EType.chillerOut && e.dest == 'shop$shop'),
    (e) => e.qty,
  );
  double shopSoldQty(String d, int shop) => _sum(
    onDate(d).where((e) => e.type == EType.shopSale && e.shop == shop),
    (e) => e.qty,
  );
  double shopSaleAmount(String d, int shop) => _sum(
    onDate(d).where(
      (e) =>
          (e.type == EType.shopSale || e.type == EType.dahiSale) &&
          e.shop == shop,
    ),
    (e) => e.total,
  );
  double shopRemaining(String d, int shop) {
    final received = _sum(
      upTo(d).where((e) => e.type == EType.chillerOut && e.dest == 'shop$shop'),
      (e) => e.qty,
    );
    final sold = _sum(
      upTo(d).where((e) => e.type == EType.shopSale && e.shop == shop),
      (e) => e.qty,
    );
    final waste = _sum(
      upTo(d).where((e) => e.type == EType.wastage && e.shop == shop),
      (e) => e.qty,
    );
    return received - sold - waste;
  }

  double dahiMade(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.dahiMade), (e) => e.qty);
  double dahiMilkUsed(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.dahiMade), (e) => e.milkUsed);
  double dahiSoldQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.dahiSale), (e) => e.qty);
  double dahiRemaining(String d) =>
      _sum(upTo(d).where((e) => e.type == EType.dahiMade), (e) => e.qty) -
      _sum(upTo(d).where((e) => e.type == EType.dahiSale), (e) => e.qty);

  /// Rate-wise sale breakdown: rate -> [qty, amount]
  Map<double, List<double>> rateBreakdown(String d) {
    final m = <double, List<double>>{};
    for (final e in onDate(d).where(
      (e) =>
          e.type == EType.shopSale ||
          e.type == EType.khataSale ||
          e.type == EType.dahiSale,
    )) {
      final v = m.putIfAbsent(e.rate, () => [0, 0]);
      v[0] += e.qty;
      v[1] += e.total;
    }
    return m;
  }

  double khataSaleAmount(String d) => _sum(
    onDate(d).where(
      (e) =>
          e.type == EType.khataSale ||
          (e.type == EType.dahiSale && e.customerId != null),
    ),
    (e) => e.total,
  );
  double khataSaleQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.khataSale), (e) => e.qty);
  double paymentsReceived(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.payment), (e) => e.total);
  double cashSaleAmount(String d) => _sum(
    onDate(d).where(
      (e) =>
          e.type == EType.shopSale ||
          (e.type == EType.dahiSale && e.shop != null),
    ),
    (e) => e.total,
  );
  double totalCashReceived(String d) => cashSaleAmount(d) + paymentsReceived(d);
  double expenses(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.expense), (e) => e.total);
  double wastageQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.wastage), (e) => e.qty);

  /// Saara record Google Drive par save karne ke liye backup JSON.
  String exportBackupJson() => const JsonEncoder.withIndent('  ').convert({
    'app': 'Mughal Dairy Milk',
    'backupVersion': 1,
    'exportedAt': DateTime.now().toIso8601String(),
    'entries': entries.map((e) => e.toJson()).toList(),
    'customers': customers.map((c) => c.toJson()).toList(),
    'staff': staff.map((c) => c.toJson()).toList(),
    'wandaLowKg': wandaLowKg,
    'whatsappNumber': whatsappNumber,
    'reportWhatsappNumber': reportWhatsappNumber,
    'defaultRate': defaultRate,
    'lastChillerClearDate': lastChillerClearDate,
    'rateHistory': rateHistory,
  });

  /// Drive se chuni backup file restore kare; ghalat file par data na badle.
  bool importBackupJson(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic> || j['entries'] is! List) return false;
      final newEntries = (j['entries'] as List)
          .map((e) => DairyEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      final newCustomers = (j['customers'] as List? ?? [])
          .map((e) => Customer.fromJson(e as Map<String, dynamic>))
          .toList();
      entries = newEntries;
      customers = newCustomers;
      staff = (j['staff'] as List? ?? [])
          .map((e) => Staff.fromJson(e as Map<String, dynamic>))
          .toList();
      wandaLowKg = (j['wandaLowKg'] as num? ?? 100).toDouble();
      final wa = j['whatsappNumber'] as String?;
      if (wa != null && wa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
        whatsappNumber = wa;
      }
      final reportWa = j['reportWhatsappNumber'] as String?;
      if (reportWa != null &&
          reportWa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
        reportWhatsappNumber = reportWa;
      }
      final rate = (j['defaultRate'] as num? ?? 0).toDouble();
      if (rate > 0) defaultRate = rate;
      lastChillerClearDate = j['lastChillerClearDate'] as String?;
      rateHistory = (j['rateHistory'] as List? ?? []).map((e) => '$e').toList();
      _save();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Customer ka total baqaya (opening + khata sale - payments), date tak.
  double customerBalance(String customerId, String upToDate) {
    final c = customerById(customerId);
    var bal = c?.openingBalance ?? 0;
    for (final e in upTo(upToDate).where((e) => e.customerId == customerId)) {
      if (e.type == EType.khataSale || e.type == EType.dahiSale) {
        bal += e.total;
      } else if (e.type == EType.payment) {
        bal -= e.total;
      }
    }
    return bal;
  }

  double customerTotalMilk(String customerId, String upToDate) => _sum(
    upTo(upToDate)
        .where((e) => e.customerId == customerId && e.type == EType.khataSale),
    (e) => e.qty,
  );
  double customerTotalAmount(String customerId, String upToDate) => _sum(
    upTo(upToDate).where(
      (e) =>
          e.customerId == customerId &&
          (e.type == EType.khataSale || e.type == EType.dahiSale),
    ),
    (e) => e.total,
  );
  double customerTotalPaid(String customerId, String upToDate) => _sum(
    upTo(upToDate)
        .where((e) => e.customerId == customerId && e.type == EType.payment),
    (e) => e.total,
  );

  List<DairyEntry> inRange(String from, String to) => entries
      .where((e) => e.date.compareTo(from) >= 0 && e.date.compareTo(to) <= 0)
      .toList();
  double rangeQty(String from, String to, String type) =>
      _sum(inRange(from, to).where((e) => e.type == type), (e) => e.qty);
  double rangeSaleAmount(String from, String to) => _sum(
    inRange(from, to).where(
      (e) =>
          e.type == EType.shopSale ||
          e.type == EType.khataSale ||
          e.type == EType.dahiSale,
    ),
    (e) => e.total,
  );
  double rangeUdhaar(String from, String to) {
    final khata = _sum(
      inRange(from, to).where(
        (e) =>
            e.type == EType.khataSale ||
            (e.type == EType.dahiSale && e.customerId != null),
      ),
      (e) => e.total,
    );
    final paid = _sum(
      inRange(from, to).where((e) => e.type == EType.payment),
      (e) => e.total,
    );
    return khata - paid;
  }

  /// Har 3 din baad chiller clear + hisab lazmi.
  bool chillerClearDue(String today) {
    final last = lastChillerClearDate;
    if (last == null) return false;
    final a = DateTime.tryParse(last);
    final b = DateTime.tryParse(today);
    if (a == null || b == null) return false;
    return b.difference(DateTime(a.year, a.month, a.day)).inDays >= 3;
  }

  String chillerPeriodStart(String today) {
    final last = DateTime.tryParse(lastChillerClearDate ?? '');
    final end = DateTime.tryParse(today) ?? DateTime.now();
    final start = last == null
        ? end.subtract(const Duration(days: 2))
        : DateTime(
            last.year,
            last.month,
            last.day,
          ).add(const Duration(days: 1));
    return dateKey(start.isAfter(end) ? end : start);
  }

  void markChillerCleared(String today) {
    lastChillerClearDate = today;
    _save();
  }

  void ensureChillerCycleStart(String today) {
    if (lastChillerClearDate == null) {
      lastChillerClearDate = today;
      _save();
    }
  }

  void setMicPosition(double x, double y) {
    micX = x;
    micY = y;
    _save();
  }

  void updateCustomer(Customer c) {
    final i = customers.indexWhere((e) => e.id == c.id);
    if (i < 0) return;
    final old = customers[i];
    if (old.rate != c.rate) {
      rateHistory.add(
        '${dateKey(DateTime.now())} ${c.name}: Rs ${old.rate.round()} -> Rs ${c.rate.round()}',
      );
    }
    customers[i] = c;
    _save();
  }

  double shopReceivedSession(String d, int shop, String session) => _sum(
    onDate(d).where(
      (e) =>
          e.type == EType.chillerOut &&
          e.dest == 'shop$shop' &&
          e.session == session,
    ),
    (e) => e.qty,
  );
  Map<double, List<double>> shopRateBreakdown(String d, int shop) {
    final m = <double, List<double>>{};
    for (final e in onDate(
      d,
    ).where((e) => e.type == EType.shopSale && e.shop == shop)) {
      final v = m.putIfAbsent(e.rate, () => [0, 0]);
      v[0] += e.qty;
      v[1] += e.total;
    }
    return m;
  }

  List<DairyEntry> expenseEntries(String d, {String? dest, int? shop}) =>
      onDate(d)
          .where(
            (e) =>
                e.type == EType.expense &&
                (dest == null || e.dest == dest) &&
                (shop == null || e.shop == shop),
          )
          .toList();
  double expensesFor(String d, {String? dest, int? shop}) =>
      _sum(expenseEntries(d, dest: dest, shop: shop), (e) => e.total);
  double totalSaleAmount(String d) => cashSaleAmount(d) + khataSaleAmount(d);
  double profit(String d) => totalSaleAmount(d) - expenses(d);
  double costPerKg(String d) =>
      farmTotal(d) > 0 ? expenses(d) / farmTotal(d) : 0;
  double cashClosing(String d) => totalCashReceived(d) - expenses(d);

  /// Farm doodh jo chiller mein enter nahi hua = leakage / hisab farq.
  double milkDifference(String d) => farmTotal(d) - chillerIn(d);
  double rangeExpenses(String from, String to) => _sum(
    inRange(from, to).where((e) => e.type == EType.expense),
    (e) => e.total,
  );
  double rangeProfit(String from, String to) =>
      rangeSaleAmount(from, to) - rangeExpenses(from, to);
  double customerRangeQty(String id, String from, String to) => _sum(
    inRange(
      from,
      to,
    ).where((e) => e.customerId == id && e.type == EType.khataSale),
    (e) => e.qty,
  );
  double customerRangeAmount(String id, String from, String to) => _sum(
    inRange(from, to).where(
      (e) =>
          e.customerId == id &&
          (e.type == EType.khataSale || e.type == EType.dahiSale),
    ),
    (e) => e.total,
  );
  double customerRangePaid(String id, String from, String to) => _sum(
    inRange(
      from,
      to,
    ).where((e) => e.customerId == id && e.type == EType.payment),
    (e) => e.total,
  );

  void addStaff(Staff m) {
    staff.add(m);
    _save();
  }

  void deleteStaff(String id) {
    staff.removeWhere((e) => e.id == id);
    _save();
  }

  void updateStaff(Staff m) {
    final i = staff.indexWhere((e) => e.id == m.id);
    if (i >= 0) {
      staff[i] = m;
      _save();
    }
  }

  void setWandaLowKg(double v) {
    if (v >= 0) {
      wandaLowKg = v;
      _save();
    }
  }

  double wandaInQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.wandaIn), (e) => e.qty);
  double wandaOutQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.wandaOut), (e) => e.qty);
  double wandaStock(String d) =>
      _sum(upTo(d).where((e) => e.type == EType.wandaIn), (e) => e.qty) -
      _sum(upTo(d).where((e) => e.type == EType.wandaOut), (e) => e.qty);
  bool wandaLow(String d) => wandaStock(d) <= wandaLowKg;

  List<DairyEntry> _staffMonth(String id, String monthPrefix, String type) =>
      entries
          .where(
            (e) =>
                e.customerId == id &&
                e.type == type &&
                e.date.startsWith(monthPrefix),
          )
          .toList();
  double staffPresentDays(String id, String monthPrefix) =>
      _sum(_staffMonth(id, monthPrefix, EType.attendance), (e) => e.qty);
  double staffAdvanceTotal(String id, String monthPrefix) =>
      _sum(_staffMonth(id, monthPrefix, EType.staffAdvance), (e) => e.total);
  double staffSalaryPaid(String id, String monthPrefix) =>
      _sum(_staffMonth(id, monthPrefix, EType.staffSalary), (e) => e.total);
  double staffPaid(String id, String monthPrefix) =>
      staffAdvanceTotal(id, monthPrefix) + staffSalaryPaid(id, monthPrefix);
  double staffEarned(String id, String monthPrefix) {
    var salary = 0.0;
    for (final m in staff) {
      if (m.id == id) salary = m.monthlySalary;
    }
    return salary / 30 * staffPresentDays(id, monthPrefix);
  }

  double staffBalance(String id, String monthPrefix) =>
      staffEarned(id, monthPrefix) - staffPaid(id, monthPrefix);

  double totalDues(String d) =>
      customers.fold(0.0, (a, c) => a + customerBalance(c.id, d));
}
