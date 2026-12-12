/// v1.0.7 extra features ki pure logic (Flutter/store dependency nahi).
///
/// Coordinator store ke DairyEntry/Customer/Supplier ko yahan ke halke
/// [ExtraEntry]/[ExtraCustomer]/[ExtraSupplier] mein map kar de, ya
/// [ExtraEntry.fromMap] se entry ka toJson map seedha de de. Tamam
/// dates 'yyyy-MM-dd' strings hain, jaisi store mein hoti hain.
///
/// payMode khaali ('') matlab purani entry, cash samjha jata hai.
library;

/// DairyEntry ka halka roop, sirf hisaab ke liye.
class ExtraEntry {
  const ExtraEntry({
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
    this.payMode = '',
    this.refId,
    this.createdAt = '',
  });

  factory ExtraEntry.fromMap(Map<String, dynamic> j) => ExtraEntry(
    id: j['id'] as String? ?? '',
    date: j['date'] as String? ?? '',
    type: j['type'] as String? ?? '',
    qty: (j['qty'] as num? ?? 0).toDouble(),
    rate: (j['rate'] as num? ?? 0).toDouble(),
    amount: (j['amount'] as num? ?? 0).toDouble(),
    shop: (j['shop'] as num?)?.toInt(),
    customerId: j['customerId'] as String?,
    dest: j['dest'] as String?,
    session: j['session'] as String?,
    payMode: j['payMode'] as String? ?? '',
    refId: j['refId'] as String?,
    createdAt: j['createdAt'] as String? ?? '',
  );

  final String id;
  final String date;
  final String type;
  final double qty;
  final double rate;
  final double amount;
  final int? shop;
  final String? customerId;
  final String? dest;
  final String? session;

  /// cash/jazzcash/easypaisa/bank; '' = purani entry = cash.
  final String payMode;

  /// Supplier id (supplierPurchase/Payment) ya mirror expense link.
  final String? refId;
  final String createdAt;

  double get total => amount != 0 ? amount : qty * rate;
  bool get isCash => payMode.isEmpty || payMode == 'cash';
}

class ExtraCustomer {
  const ExtraCustomer({
    required this.id,
    required this.name,
    this.openingBalance = 0,
    this.archived = false,
  });

  final String id;
  final String name;
  final double openingBalance;
  final bool archived;
}

class ExtraSupplier {
  const ExtraSupplier({
    required this.id,
    required this.name,
    this.openingBalance = 0,
    this.archived = false,
  });

  final String id;
  final String name;
  final double openingBalance;
  final bool archived;
}

DateTime? _parseDate(String d) => DateTime.tryParse(d);

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------------
// Day close: expected cash
// ---------------------------------------------------------------------

class DayCloseResult {
  const DayCloseResult({
    required this.date,
    required this.shopCashSale,
    required this.khataCashPayment,
    required this.cashExpense,
    required this.expectedCash,
  });

  final String date;

  /// Shop ki cash sale (doodh + shop par dahi), jazzcash/bank wali nahi.
  final double shopCashSale;

  /// Khata customers se cash wasooli (payment, cash mode).
  final double khataCashPayment;

  /// Cash kharcha (expense, cash mode). Supplier payment agar mirror
  /// expense bana hai to yahin ginna jata hai, dobara nahi.
  final double cashExpense;

  /// shopCashSale + khataCashPayment - cashExpense.
  final double expectedCash;

  /// Asal gina cash minus expected; manfi = cash kam, musbat = zyada.
  double difference(double actualCash) => actualCash - expectedCash;
}

/// [date] ke din drawer mein kitna cash hona chahiye.
///
/// Sirf aik shop hai: purani shop2 entries (shop == 2 / dest shop2)
/// is hisaab mein nahi aatin, wo sirf history/report ke liye hain.
DayCloseResult dayCloseExpectedCash(List<ExtraEntry> entries, String date) {
  var shopSale = 0.0;
  var khataPayment = 0.0;
  var expense = 0.0;
  for (final e in entries) {
    if (e.date != date || !e.isCash) continue;
    switch (e.type) {
      case 'shopSale':
        if (e.shop != 2) shopSale += e.total;
      case 'dahiSale':
        // Shop par dahi sale bhi shop cash hai; khata dahi nahi
        // (us ki wasooli payment entry se aayegi).
        final onShop = e.shop == 1 || e.dest == 'shop1' || e.dest == 'shop';
        if (onShop) shopSale += e.total;
      case 'payment':
        khataPayment += e.total;
      case 'expense':
        expense += e.total;
    }
  }
  return DayCloseResult(
    date: date,
    shopCashSale: shopSale,
    khataCashPayment: khataPayment,
    cashExpense: expense,
    expectedCash: shopSale + khataPayment - expense,
  );
}

// ---------------------------------------------------------------------
// Supplier baqaya
// ---------------------------------------------------------------------

class SupplierBalance {
  const SupplierBalance({
    required this.supplier,
    required this.purchased,
    required this.paid,
    required this.balance,
  });

  final ExtraSupplier supplier;

  /// Kul khareed (supplierPurchase, refId = supplier id).
  final double purchased;

  /// Kul adaigi (supplierPayment, refId = supplier id).
  final double paid;

  /// Baqaya dena hai: opening + purchased - paid.
  /// Manfi matlab supplier ke paas advance para hai.
  final double balance;
}

SupplierBalance supplierBalance(
  ExtraSupplier supplier,
  List<ExtraEntry> entries,
) {
  var purchased = 0.0;
  var paid = 0.0;
  for (final e in entries) {
    if (e.refId != supplier.id) continue;
    if (e.type == 'supplierPurchase') purchased += e.total;
    if (e.type == 'supplierPayment') paid += e.total;
  }
  return SupplierBalance(
    supplier: supplier,
    purchased: purchased,
    paid: paid,
    balance: supplier.openingBalance + purchased - paid,
  );
}

/// Sab suppliers ke baqaya, zyada baqaya pehle. Archived bhi shamil
/// hain agar baqaya bacha ho; coordinator chahe to filter kar le.
List<SupplierBalance> supplierBalances(
  List<ExtraSupplier> suppliers,
  List<ExtraEntry> entries,
) {
  final out = suppliers.map((s) => supplierBalance(s, entries)).toList()
    ..sort((a, b) => b.balance.compareTo(a.balance));
  return out;
}

// ---------------------------------------------------------------------
// Chiller temperature + safai (har 3 din)
// ---------------------------------------------------------------------

class ChillerTempStatus {
  const ChillerTempStatus({
    required this.lastTempC,
    required this.lastDate,
    required this.lastSession,
    required this.recordedToday,
    required this.isHigh,
  });

  /// Aakhri darj temperature (C), null agar kabhi darj nahi hua.
  final double? lastTempC;
  final String? lastDate;
  final String? lastSession;

  /// Aaj temperature darj hua ya nahi (reminder ke liye).
  final bool recordedToday;

  /// Aakhri temperature [warnAboveC] se zyada hai.
  final bool isHigh;
}

ChillerTempStatus chillerTempStatus(
  List<ExtraEntry> entries,
  DateTime today, {
  double warnAboveC = 6,
}) {
  ExtraEntry? last;
  var recordedToday = false;
  final todayKey = _dateKey(today);
  for (final e in entries) {
    if (e.type != 'chillerTemp') continue;
    if (e.date == todayKey) recordedToday = true;
    if (last == null ||
        e.date.compareTo(last.date) > 0 ||
        (e.date == last.date && e.createdAt.compareTo(last.createdAt) >= 0)) {
      last = e;
    }
  }
  return ChillerTempStatus(
    lastTempC: last?.qty,
    lastDate: last?.date,
    lastSession: last?.session,
    recordedToday: recordedToday,
    isHigh: last != null && last.qty > warnAboveC,
  );
}

class ChillerCleanStatus {
  const ChillerCleanStatus({
    required this.lastCleanDate,
    required this.dueDate,
    required this.daysSinceClean,
    required this.isDue,
    required this.overdueDays,
  });

  /// Aakhri safai ki date, null agar kabhi darj nahi hui.
  final String? lastCleanDate;

  /// Agli safai ki date (aakhri + [intervalDays]); kabhi safai na hui
  /// ho to aaj hi due hai, dueDate null.
  final String? dueDate;

  /// Aakhri safai ko kitne din hue; null agar kabhi nahi hui.
  final int? daysSinceClean;

  /// Safai ka waqt aa gaya (dueDate aaj ya guzar gaya, ya kabhi nahi).
  final bool isDue;

  /// Due date se kitne din upar; due na ho to 0.
  final int overdueDays;
}

/// Chiller safai har [intervalDays] din (default 3) due hoti hai.
ChillerCleanStatus chillerCleanStatus(
  List<ExtraEntry> entries,
  DateTime today, {
  int intervalDays = 3,
}) {
  String? last;
  for (final e in entries) {
    if (e.type != 'chillerClean') continue;
    if (last == null || e.date.compareTo(last) > 0) last = e.date;
  }
  final todayDate = DateTime(today.year, today.month, today.day);
  if (last == null || _parseDate(last) == null) {
    return const ChillerCleanStatus(
      lastCleanDate: null,
      dueDate: null,
      daysSinceClean: null,
      isDue: true,
      overdueDays: 0,
    );
  }
  final lastDate = _parseDate(last)!;
  final due = DateTime(
    lastDate.year,
    lastDate.month,
    lastDate.day,
  ).add(Duration(days: intervalDays));
  final daysSince = todayDate
      .difference(DateTime(lastDate.year, lastDate.month, lastDate.day))
      .inDays;
  final overdue = todayDate.difference(due).inDays;
  return ChillerCleanStatus(
    lastCleanDate: last,
    dueDate: _dateKey(due),
    daysSinceClean: daysSince,
    isDue: overdue >= 0,
    overdueDays: overdue > 0 ? overdue : 0,
  );
}

// ---------------------------------------------------------------------
// Dahi batch: expiry = banane ki date + 2 din, purani pehle bikti hai
// ---------------------------------------------------------------------

enum DahiBatchState { fresh, expiresToday, expired, soldOut }

class DahiBatch {
  const DahiBatch({
    required this.entryId,
    required this.madeDate,
    required this.expiryDate,
    required this.madeKg,
    required this.soldKg,
    required this.remainingKg,
    required this.state,
  });

  final String entryId;
  final String madeDate;

  /// madeDate + 2 din; is din tak bech sakte hain.
  final String expiryDate;
  final double madeKg;

  /// FIFO hisaab se is batch se biki dahi.
  final double soldKg;
  final double remainingKg;
  final DahiBatchState state;
}

/// Dahi batches purani pehle (sell-first order mein sorted).
///
/// dahiSale entries FIFO tareeqe se sab se purane batch se kat-ti hain
/// (sale apni date se pehle bane batch se hi kat sakti hai). Jo sale
/// kisi batch se match na ho wo nazar-andaz hoti hai.
List<DahiBatch> dahiBatches(List<ExtraEntry> entries, DateTime today) {
  final made = entries.where((e) => e.type == 'dahiMade' && e.qty > 0).toList()
    ..sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : a.createdAt.compareTo(b.createdAt);
    });
  final sales = entries.where((e) => e.type == 'dahiSale' && e.qty > 0).toList()
    ..sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : a.createdAt.compareTo(b.createdAt);
    });
  final remaining = made.map((e) => e.qty).toList();
  for (final sale in sales) {
    var left = sale.qty;
    for (var i = 0; i < made.length && left > 0; i++) {
      if (made[i].date.compareTo(sale.date) > 0) break;
      if (remaining[i] <= 0) continue;
      final take = remaining[i] < left ? remaining[i] : left;
      remaining[i] -= take;
      left -= take;
    }
  }
  final todayKey = _dateKey(today);
  final out = <DahiBatch>[];
  for (var i = 0; i < made.length; i++) {
    final e = made[i];
    final madeDate = _parseDate(e.date);
    final expiry = madeDate == null
        ? e.date
        : _dateKey(
            DateTime(
              madeDate.year,
              madeDate.month,
              madeDate.day,
            ).add(const Duration(days: 2)),
          );
    final rem = remaining[i] < 0.0001 ? 0.0 : remaining[i];
    final state = rem == 0
        ? DahiBatchState.soldOut
        : expiry.compareTo(todayKey) < 0
        ? DahiBatchState.expired
        : expiry == todayKey
        ? DahiBatchState.expiresToday
        : DahiBatchState.fresh;
    out.add(
      DahiBatch(
        entryId: e.id,
        madeDate: e.date,
        expiryDate: expiry,
        madeKg: e.qty,
        soldKg: e.qty - rem,
        remainingKg: rem,
        state: state,
      ),
    );
  }
  // Purani pehle: expiry ke hisaab se, bachi hui pehle dikhao.
  out.sort((a, b) {
    final aDone = a.state == DahiBatchState.soldOut ? 1 : 0;
    final bDone = b.state == DahiBatchState.soldOut ? 1 : 0;
    if (aDone != bDone) return aDone - bDone;
    return a.expiryDate.compareTo(b.expiryDate);
  });
  return out;
}

// ---------------------------------------------------------------------
// Entry miss reminders
// ---------------------------------------------------------------------

/// Aik rozana entry jo waqt par na ho to reminder bane.
class EntryReminderRule {
  const EntryReminderRule({
    required this.code,
    required this.label,
    required this.hour,
    required this.minute,
    required this.entryTypes,
    this.session,
    this.dest,
  });

  /// Stable code, masalan 'farmSubah'.
  final String code;

  /// English first, Urdu second label.
  final String label;

  /// Is waqt ke baad entry na ho to reminder due hai.
  final int hour;
  final int minute;

  /// In types mein se koi aik aaj darj ho to reminder khatam.
  final List<String> entryTypes;

  /// Session bhi match karna ho to (subah/dopahar/shaam).
  final String? session;

  /// Dest bhi match karna ho to (masalan 'shop1').
  final String? dest;
}

/// Default rozana reminders; coordinator apni marzi se badal sakta hai.
const defaultEntryReminderRules = <EntryReminderRule>[
  EntryReminderRule(
    code: 'farmSubah',
    label: 'Morning farm milk / صبح کا فارم دودھ',
    hour: 9,
    minute: 0,
    entryTypes: ['farm', 'chillerIn'],
    session: 'subah',
  ),
  EntryReminderRule(
    code: 'shopSubah',
    label: 'Morning shop milk / صبح دکان کا دودھ',
    hour: 10,
    minute: 0,
    entryTypes: ['chillerOut'],
    session: 'subah',
    dest: 'shop1',
  ),
  EntryReminderRule(
    code: 'chillerTemp',
    label: 'Chiller temperature / چلر کا درجہ حرارت',
    hour: 12,
    minute: 0,
    entryTypes: ['chillerTemp'],
  ),
  EntryReminderRule(
    code: 'shopShaam',
    label: 'Evening shop milk / شام دکان کا دودھ',
    hour: 20,
    minute: 0,
    entryTypes: ['chillerOut'],
    session: 'shaam',
    dest: 'shop1',
  ),
  EntryReminderRule(
    code: 'dayClose',
    label: 'Day close cash / دن کا کیش بند',
    hour: 21,
    minute: 30,
    entryTypes: ['dayClose'],
  ),
];

class EntryReminder {
  const EntryReminder({required this.rule, required this.dueAt});

  final EntryReminderRule rule;

  /// Aaj ka wo waqt jis ke baad ye reminder due hua.
  final DateTime dueAt;
}

/// [now] tak jo rozana entries darj nahi huin, un ke reminders.
/// Waqt se pehle wale rules shamil nahi hote.
List<EntryReminder> dueEntryReminders(
  List<ExtraEntry> entries,
  DateTime now, {
  List<EntryReminderRule> rules = defaultEntryReminderRules,
}) {
  final todayKey = _dateKey(now);
  final out = <EntryReminder>[];
  for (final rule in rules) {
    final dueAt = DateTime(
      now.year,
      now.month,
      now.day,
      rule.hour,
      rule.minute,
    );
    if (now.isBefore(dueAt)) continue;
    final done = entries.any(
      (e) =>
          e.date == todayKey &&
          rule.entryTypes.contains(e.type) &&
          (rule.session == null || e.session == rule.session) &&
          (rule.dest == null || e.dest == rule.dest),
    );
    if (!done) out.add(EntryReminder(rule: rule, dueAt: dueAt));
  }
  return out;
}

// ---------------------------------------------------------------------
// Purana udhaar
// ---------------------------------------------------------------------

class OldUdhaar {
  const OldUdhaar({
    required this.customer,
    required this.balance,
    required this.oldestUnpaidDate,
    required this.ageDays,
  });

  final ExtraCustomer customer;

  /// Kul baqaya: opening + khata/dahi udhaar - wasooli.
  final double balance;

  /// Sab se purani wo sale jis ka paisa abhi baki hai (FIFO hisaab).
  /// Opening balance baki ho to null (us ki date maloom nahi).
  final String? oldestUnpaidDate;

  /// Oldest unpaid kitne din purana hai. Opening balance par
  /// [oldUdhaar] ke minAgeDays se zyada rakha jata hai taake wo
  /// hamesha purana ginna jaye.
  final int ageDays;
}

/// Jin customers ka udhaar [minAgeDays] (default 30) din se purana
/// baki hai, sab se purana pehle. Archived customer ka baqaya bhi
/// aata hai (paisa to lena hai), flag customer.archived mein hai.
List<OldUdhaar> oldUdhaar(
  List<ExtraCustomer> customers,
  List<ExtraEntry> entries,
  DateTime today, {
  int minAgeDays = 30,
}) {
  final todayDate = DateTime(today.year, today.month, today.day);
  final out = <OldUdhaar>[];
  for (final c in customers) {
    // Udhaar wali sales date ke hisaab se; opening balance sab se pehle.
    final sales =
        entries
            .where(
              (e) =>
                  e.customerId == c.id &&
                  (e.type == 'khataSale' ||
                      (e.type == 'dahiSale' &&
                          e.shop != 1 &&
                          e.dest != 'shop1')),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    var paid = entries
        .where((e) => e.customerId == c.id && e.type == 'payment')
        .fold(0.0, (sum, e) => sum + e.total);
    final balance =
        c.openingBalance + sales.fold(0.0, (sum, e) => sum + e.total) - paid;
    if (balance <= 0.0001) continue;

    // FIFO: wasooli pehle opening, phir purani sales kaat-ti hai.
    String? oldestDate;
    var openingLeft = c.openingBalance;
    if (openingLeft > 0) {
      final take = paid < openingLeft ? paid : openingLeft;
      openingLeft -= take;
      paid -= take;
    }
    if (openingLeft <= 0.0001) {
      for (final sale in sales) {
        var left = sale.total;
        if (paid >= left) {
          paid -= left;
          left = 0;
        } else {
          left -= paid;
          paid = 0;
        }
        if (left > 0.0001) {
          oldestDate = sale.date;
          break;
        }
      }
    }
    final parsed = oldestDate == null ? null : _parseDate(oldestDate);
    final age = parsed == null
        ? minAgeDays + 1
        : todayDate
              .difference(DateTime(parsed.year, parsed.month, parsed.day))
              .inDays;
    if (age >= minAgeDays) {
      out.add(
        OldUdhaar(
          customer: c,
          balance: balance,
          oldestUnpaidDate: oldestDate,
          ageDays: age,
        ),
      );
    }
  }
  out.sort((a, b) => b.ageDays.compareTo(a.ageDays));
  return out;
}
