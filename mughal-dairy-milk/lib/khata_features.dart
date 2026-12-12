import 'package:flutter/material.dart';

import 'motion.dart';
import 'store.dart';

/// v1.0.7 khata features: pure logic + widgets.
/// English first, Urdu second. Bold kg/Rs har jagah.
///
/// Contract (V107_SPEC.md): DairyEntry.payMode (''/cash/jazzcash/
/// easypaisa/bank) aur Customer.archived naye fields hain. Store doosra
/// agent badal raha hai, is liye ye dono yahan safe accessor se parhe
/// jate hain: purane store par default (cash / not archived), naye
/// store par asal value. Baqi sab maujooda store types par hai.

const _green = Color(0xFF0B3D22);
const _gold = Color(0xFFC9A227);
const _goldSoft = Color(0xFFF3E9C8);
const _ink = Color(0xFF17211A);
const _muted = Color(0xFF5B6B5F);
const _border = Color(0xFFE3DFCE);
const _advanceGreen = Color(0xFF1B7A43);
const _dueRed = Color(0xFFB3261E);

const double _eps = 0.01;

/// Entry ka payment mode (contract field, purane store par '').
String entryPayMode(DairyEntry e) {
  try {
    // ignore: avoid_dynamic_calls
    final v = (e as dynamic).payMode;
    return v is String ? v : '';
  } catch (_) {
    return '';
  }
}

/// Customer archived hai ya nahi (contract field, purane par false).
bool customerArchived(Customer c) {
  try {
    // ignore: avoid_dynamic_calls
    final v = (c as dynamic).archived;
    return v is bool && v;
  } catch (_) {
    return false;
  }
}

// ---------------------------------------------------------------------
// Formatting (bold kg/Rs ke saath istemal ke liye)
// ---------------------------------------------------------------------

String _comma(num v) {
  final s = v.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// '12 kg' / '12.5 kg'
String khataFmtKg(double v) =>
    '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1)} kg';

/// 'Rs 12,345'; negative par '-Rs 500'.
String khataFmtRs(double v) =>
    v < -_eps ? '-Rs ${_comma(v)}' : 'Rs ${_comma(v)}';

// ---------------------------------------------------------------------
// Payment mode
// ---------------------------------------------------------------------

/// Dropdown / choice chips ke liye modes (contract values).
const List<String> khataPayModes = ['cash', 'jazzcash', 'easypaisa', 'bank'];

/// '' (purani entries) = Cash. Unknown value jaisi hai waisi.
String payModeLabel(String mode) {
  switch (mode.trim().toLowerCase()) {
    case '':
    case 'cash':
      return 'Cash / نقد';
    case 'jazzcash':
      return 'JazzCash / جاز کیش';
    case 'easypaisa':
      return 'EasyPaisa / ایزی پیسہ';
    case 'bank':
      return 'Bank / بینک';
    default:
      return mode.trim();
  }
}

// ---------------------------------------------------------------------
// Udhaar umar (age) badge logic: 7 / 15 / 30 din
// ---------------------------------------------------------------------

enum UdhaarAge {
  /// Baqaya nahi, ya 7 din se kam purana.
  none,

  /// 7-14 din.
  week,

  /// 15-29 din.
  fortnight,

  /// 30+ din.
  month,
}

UdhaarAge udhaarAgeForDays(int? days) {
  if (days == null || days < 7) return UdhaarAge.none;
  if (days < 15) return UdhaarAge.week;
  if (days < 30) return UdhaarAge.fortnight;
  return UdhaarAge.month;
}

extension UdhaarAgeX on UdhaarAge {
  Color get color => switch (this) {
    UdhaarAge.none => _advanceGreen,
    UdhaarAge.week => const Color(0xFFB07D10), // amber
    UdhaarAge.fortnight => const Color(0xFFD35400), // orange
    UdhaarAge.month => _dueRed,
  };

  Color get background => switch (this) {
    UdhaarAge.none => const Color(0xFFE6F4EA),
    UdhaarAge.week => const Color(0xFFFFF3CD),
    UdhaarAge.fortnight => const Color(0xFFFFE8D6),
    UdhaarAge.month => const Color(0xFFFDECEA),
  };

  /// Badge text, masalan '15+ days due / 15+ دن بقایا'.
  String label(int? days) {
    final d = days ?? 0;
    return switch (this) {
      UdhaarAge.none => '',
      UdhaarAge.week => '$d days due / $d دن بقایا',
      UdhaarAge.fortnight => '$d days due / $d دن بقایا',
      UdhaarAge.month => '$d days due / $d دن بقایا',
    };
  }
}

int? _daysBetween(String from, String to) {
  final a = DateTime.tryParse(from);
  final b = DateTime.tryParse(to);
  if (a == null || b == null) return null;
  return DateTime(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime(a.year, a.month, a.day)).inDays;
}

// ---------------------------------------------------------------------
// Customer summary (baqaya / advance / sab se purana unpaid udhaar)
// ---------------------------------------------------------------------

class KhataSummary {
  const KhataSummary({
    required this.customer,
    required this.totalMilkKg,
    required this.totalDahiKg,
    required this.milkAmount,
    required this.dahiAmount,
    required this.totalPaid,
    required this.balance,
    required this.oldestUnpaidDate,
    required this.oldestUnpaidIsOpening,
    required this.udhaarDays,
  });

  final Customer customer;
  final double totalMilkKg;
  final double totalDahiKg;
  final double milkAmount;
  final double dahiAmount;
  final double totalPaid;

  /// Opening + doodh + dahi - payments. Negative = advance.
  final double balance;

  /// Sab se purani unpaid sale ki date (yyyy-MM-dd), FIFO approx.
  /// Opening balance unpaid ho to null (us ki date maloom nahi).
  final String? oldestUnpaidDate;
  final bool oldestUnpaidIsOpening;

  /// Aaj (upToDate) se oldest unpaid tak din; maloom na ho to null.
  final int? udhaarDays;

  double get totalAmount => milkAmount + dahiAmount;
  bool get hasDue => balance > _eps;
  bool get isAdvance => balance < -_eps;
  double get advanceAmount => isAdvance ? -balance : 0;
  bool get isClear => !hasDue && !isAdvance;
  UdhaarAge get age => hasDue ? udhaarAgeForDays(udhaarDays) : UdhaarAge.none;

  /// Purana udhaar: opening unpaid, ya [oldDueDays]+ din purana baqaya.
  bool isOldDue({int oldDueDays = 7}) =>
      hasDue && (oldestUnpaidIsOpening || (udhaarDays ?? -1) >= oldDueDays);
}

bool _isCustomerSale(DairyEntry e) =>
    e.type == EType.khataSale || e.type == EType.dahiSale;

/// Ek customer ka hisaab [upToDate] tak (inclusive).
/// Oldest unpaid: FIFO queue - opening sab se pehle, phir date-wise
/// sales; payments sab se purani debt pehle khatam karti hain (approx,
/// kyunke payment kisi khaas sale se link nahi hoti).
KhataSummary summarizeCustomer(
  Customer customer,
  List<DairyEntry> entries, {
  required String upToDate,
}) {
  final mine =
      entries
          .where(
            (e) =>
                e.customerId == customer.id &&
                e.date.compareTo(upToDate) <= 0 &&
                (_isCustomerSale(e) || e.type == EType.payment),
          )
          .toList()
        ..sort((a, b) {
          final d = a.date.compareTo(b.date);
          if (d != 0) return d;
          final c = a.createdAt.compareTo(b.createdAt);
          return c != 0 ? c : a.id.compareTo(b.id);
        });

  var milkKg = 0.0, dahiKg = 0.0, milkAmt = 0.0, dahiAmt = 0.0, paid = 0.0;
  // FIFO debt queue: (date ya null=opening, baqi raqam)
  final queue = <(String?, double)>[];
  if (customer.openingBalance > _eps) {
    queue.add((null, customer.openingBalance));
  }
  // Opening advance (negative) pehli sales ko pehle cover karega:
  var credit = customer.openingBalance < -_eps ? -customer.openingBalance : 0.0;

  for (final e in mine) {
    if (e.type == EType.payment) {
      paid += e.total;
      var left = e.total;
      while (left > _eps && queue.isNotEmpty) {
        final (date, amt) = queue.first;
        if (amt <= left + _eps) {
          left -= amt;
          queue.removeAt(0);
        } else {
          queue[0] = (date, amt - left);
          left = 0;
        }
      }
      if (left > _eps) credit += left; // zyada payment = advance
    } else {
      if (e.type == EType.khataSale) {
        milkKg += e.qty;
        milkAmt += e.total;
      } else {
        dahiKg += e.qty;
        dahiAmt += e.total;
      }
      var amt = e.total;
      if (credit > _eps) {
        final used = credit < amt ? credit : amt;
        credit -= used;
        amt -= used;
      }
      if (amt > _eps) queue.add((e.date, amt));
    }
  }

  final balance = customer.openingBalance + milkAmt + dahiAmt - paid;
  String? oldestDate;
  var oldestIsOpening = false;
  if (balance > _eps && queue.isNotEmpty) {
    oldestDate = queue.first.$1;
    oldestIsOpening = oldestDate == null;
  }
  return KhataSummary(
    customer: customer,
    totalMilkKg: milkKg,
    totalDahiKg: dahiKg,
    milkAmount: milkAmt,
    dahiAmount: dahiAmt,
    totalPaid: paid,
    balance: balance,
    oldestUnpaidDate: oldestDate,
    oldestUnpaidIsOpening: oldestIsOpening,
    udhaarDays: oldestDate == null ? null : _daysBetween(oldestDate, upToDate),
  );
}

// ---------------------------------------------------------------------
// Search / filter / sort
// ---------------------------------------------------------------------

enum KhataFilter {
  all('All / سب'),
  due('Balance Due / بقایا'),
  oldDue('Old Due / پرانا ادھار');

  const KhataFilter(this.label);
  final String label;
}

String _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

bool _matchesQuery(Customer c, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  if (c.name.toLowerCase().contains(q)) return true;
  final qd = _digits(q);
  if (qd.isEmpty) return false;
  final phone = _digits(c.phone);
  if (phone.contains(qd)) return true;
  // 0309... search 92309... par bhi mile, aur ulta bhi.
  final qIntl = qd.startsWith('0') ? '92${qd.substring(1)}' : qd;
  final pIntl = phone.startsWith('0') ? '92${phone.substring(1)}' : phone;
  return pIntl.contains(qIntl) || qIntl.contains(pIntl) && pIntl.isNotEmpty;
}

/// Baqaya zyada wala pehle; barabar ho to naam A-Z.
void sortKhataSummaries(List<KhataSummary> list) {
  list.sort((a, b) {
    final d = b.balance.compareTo(a.balance);
    return d != 0
        ? d
        : a.customer.name.toLowerCase().compareTo(
            b.customer.name.toLowerCase(),
          );
  });
}

/// Search (naam/phone) + filter (sab/baqaya/purana udhaar) + sort
/// baqaya descending. Archived default chhupe rehte hain.
List<KhataSummary> filterKhata({
  required List<Customer> customers,
  required List<DairyEntry> entries,
  required String today,
  String query = '',
  KhataFilter filter = KhataFilter.all,
  int oldDueDays = 7,
  bool includeArchived = false,
}) {
  final out = <KhataSummary>[];
  for (final c in customers) {
    if (!includeArchived && customerArchived(c)) continue;
    if (!_matchesQuery(c, query)) continue;
    final s = summarizeCustomer(c, entries, upToDate: today);
    final keep = switch (filter) {
      KhataFilter.all => true,
      KhataFilter.due => s.hasDue,
      KhataFilter.oldDue => s.isOldDue(oldDueDays: oldDueDays),
    };
    if (keep) out.add(s);
  }
  sortKhataSummaries(out);
  return out;
}

// ---------------------------------------------------------------------
// Date-wise hisaab: ek date = ek box, do lines (doodh / payment),
// dahi alag, cumulative baqaya opening samet.
// ---------------------------------------------------------------------

class DateHisaab {
  const DateHisaab({
    required this.date,
    required this.milkKg,
    required this.milkAmount,
    required this.milkEntries,
    required this.dahiKg,
    required this.dahiAmount,
    required this.dahiEntries,
    required this.paymentAmount,
    required this.paymentEntries,
    required this.balanceBefore,
    required this.balanceAfter,
  });

  final String date; // yyyy-MM-dd
  final double milkKg;
  final double milkAmount;
  final List<DairyEntry> milkEntries;
  final double dahiKg;
  final double dahiAmount;
  final List<DairyEntry> dahiEntries;
  final double paymentAmount;
  final List<DairyEntry> paymentEntries;

  /// Is date se pehle ka cumulative baqaya (opening samet).
  final double balanceBefore;

  /// Is date tak ka cumulative baqaya. Negative = advance.
  final double balanceAfter;

  bool get hasMilk => milkEntries.isNotEmpty;
  bool get hasDahi => dahiEntries.isNotEmpty;
  bool get hasPayment => paymentEntries.isNotEmpty;
  bool get isAdvanceAfter => balanceAfter < -_eps;

  /// Is date ki payments ke modes, alag alag, order ke saath.
  List<String> get payModeLabels {
    final seen = <String>{};
    final out = <String>[];
    for (final e in paymentEntries) {
      final label = payModeLabel(entryPayMode(e));
      if (seen.add(label)) out.add(label);
    }
    return out;
  }
}

/// Customer ka date-wise hisaab. Cumulative baqaya hamesha shuru
/// (opening) se gin kar aata hai, chahe [from] baad ki date ho.
/// [newestFirst] true (default) = taaza date pehle (UI ke liye).
List<DateHisaab> dateWiseHisaab({
  required Customer customer,
  required List<DairyEntry> entries,
  String? from,
  String? to,
  bool newestFirst = true,
}) {
  final mine =
      entries
          .where(
            (e) =>
                e.customerId == customer.id &&
                (_isCustomerSale(e) || e.type == EType.payment),
          )
          .toList()
        ..sort((a, b) {
          final d = a.date.compareTo(b.date);
          if (d != 0) return d;
          final c = a.createdAt.compareTo(b.createdAt);
          return c != 0 ? c : a.id.compareTo(b.id);
        });

  final out = <DateHisaab>[];
  var balance = customer.openingBalance;
  var i = 0;
  while (i < mine.length) {
    final date = mine[i].date;
    final milk = <DairyEntry>[], dahi = <DairyEntry>[], pay = <DairyEntry>[];
    while (i < mine.length && mine[i].date == date) {
      final e = mine[i++];
      switch (e.type) {
        case EType.khataSale:
          milk.add(e);
        case EType.dahiSale:
          dahi.add(e);
        default:
          pay.add(e);
      }
    }
    double sum(List<DairyEntry> l, double Function(DairyEntry) f) =>
        l.fold(0.0, (a, e) => a + f(e));
    final before = balance;
    final milkAmt = sum(milk, (e) => e.total);
    final dahiAmt = sum(dahi, (e) => e.total);
    final payAmt = sum(pay, (e) => e.total);
    balance = before + milkAmt + dahiAmt - payAmt;
    if (from != null && date.compareTo(from) < 0) continue;
    if (to != null && date.compareTo(to) > 0) continue;
    out.add(
      DateHisaab(
        date: date,
        milkKg: sum(milk, (e) => e.qty),
        milkAmount: milkAmt,
        milkEntries: milk,
        dahiKg: sum(dahi, (e) => e.qty),
        dahiAmount: dahiAmt,
        dahiEntries: dahi,
        paymentAmount: payAmt,
        paymentEntries: pay,
        balanceBefore: before,
        balanceAfter: balance,
      ),
    );
  }
  return newestFirst ? out.reversed.toList() : out;
}

// ---------------------------------------------------------------------
// Statement + reminder text (WhatsApp ke liye)
// ---------------------------------------------------------------------

/// Customer statement: date-wise lines + totals + final baqaya/advance.
/// [from]/[to] dein to us period ki lines, lekin final baqaya [to]
/// (ya aakhir) tak ka cumulative hota hai.
String customerStatementText({
  required Customer customer,
  required List<DairyEntry> entries,
  String? from,
  String? to,
  String shopName = 'Mughal Dairy Milk',
}) {
  final days = dateWiseHisaab(
    customer: customer,
    entries: entries,
    from: from,
    to: to,
    newestFirst: false,
  );
  final summary = summarizeCustomer(
    customer,
    entries,
    upToDate: to ?? '9999-12-31',
  );
  // Period se pehle ka baqaya (opening samet), agar period diya ho.
  final previous = days.isNotEmpty ? days.first.balanceBefore : summary.balance;

  final b = StringBuffer()
    ..writeln(shopName)
    ..writeln('Customer Statement / کسٹمر اسٹیٹمنٹ')
    ..writeln('Customer / کسٹمر: ${customer.name}');
  if (customer.phone.isNotEmpty) {
    b.writeln('Phone / فون: ${customer.phone}');
  }
  b.writeln('Rate / ریٹ: ${khataFmtRs(customer.rate)}/kg');
  if (from != null || to != null) {
    b.writeln('Period / مدت: ${from ?? '...'} to ${to ?? '...'}');
  }
  if (previous.abs() > _eps) {
    b.writeln(
      previous > 0
          ? 'Previous Balance / پچھلا بقایا: ${khataFmtRs(previous)}'
          : 'Previous Advance / پچھلا ایڈوانس: ${khataFmtRs(-previous)}',
    );
  }
  b.writeln('------------------------------');
  if (days.isEmpty) {
    b.writeln('No entry in this period. / اس مدت میں کوئی انٹری نہیں۔');
  }
  for (final d in days) {
    b.writeln(d.date);
    if (d.hasMilk) {
      b.writeln(
        '  Milk / دودھ: ${khataFmtKg(d.milkKg)} = ${khataFmtRs(d.milkAmount)}',
      );
    }
    if (d.hasDahi) {
      b.writeln(
        '  Yogurt / دہی: ${khataFmtKg(d.dahiKg)} = ${khataFmtRs(d.dahiAmount)}',
      );
    }
    if (d.hasPayment) {
      b.writeln(
        '  Paid / وصول: ${khataFmtRs(d.paymentAmount)}'
        ' (${d.payModeLabels.join(', ')})',
      );
    }
    b.writeln(
      d.isAdvanceAfter
          ? '  Advance / ایڈوانس: ${khataFmtRs(-d.balanceAfter)}'
          : '  Balance / بقایا: ${khataFmtRs(d.balanceAfter)}',
    );
  }
  b
    ..writeln('------------------------------')
    ..writeln(
      'Total Milk / کل دودھ: ${khataFmtKg(days.fold(0.0, (a, d) => a + d.milkKg))}'
      ' = ${khataFmtRs(days.fold(0.0, (a, d) => a + d.milkAmount))}',
    );
  final dahiKg = days.fold(0.0, (a, d) => a + d.dahiKg);
  if (dahiKg > _eps) {
    b.writeln(
      'Total Yogurt / کل دہی: ${khataFmtKg(dahiKg)}'
      ' = ${khataFmtRs(days.fold(0.0, (a, d) => a + d.dahiAmount))}',
    );
  }
  b.writeln(
    'Total Paid / کل وصول: '
    '${khataFmtRs(days.fold(0.0, (a, d) => a + d.paymentAmount))}',
  );
  if (summary.isAdvance) {
    b.writeln(
      'Advance / ایڈوانس: ${khataFmtRs(summary.advanceAmount)}'
      ' (aap ke paisay hamaray paas hain)',
    );
  } else {
    b.writeln('Balance Due / بقایا: ${khataFmtRs(summary.balance)}');
  }
  b.write('Shukriya / شکریہ');
  return b.toString();
}

/// Payment reminder (baqaya ho to), warna shukriya/advance text.
String khataReminderText({
  required Customer customer,
  required double balance,
  int? udhaarDays,
  String shopName = 'Mughal Dairy Milk',
}) {
  if (balance < -_eps) {
    return 'Assalam o Alaikum ${customer.name}, $shopName ki taraf se '
        'shukriya. Aap ka Advance / ایڈوانس ${khataFmtRs(-balance)} '
        'hamaray paas hai, doodh mein adjust ho jaye ga.';
  }
  if (balance <= _eps) {
    return 'Assalam o Alaikum ${customer.name}, $shopName ki taraf se '
        'shukriya. Aap ka hisaab clear hai, koi baqaya nahi.';
  }
  final age = (udhaarDays != null && udhaarDays >= 7)
      ? ' Ye baqaya $udhaarDays din se hai.'
      : '';
  return 'Assalam o Alaikum ${customer.name}, $shopName ka '
      'Balance Due / بقایا ${khataFmtRs(balance)} hai.$age '
      'Meharbani karke ada kar dein. Shukriya.';
}

// ---------------------------------------------------------------------
// Widgets
// ---------------------------------------------------------------------

/// Udhaar umar ka rang badge. Age none ho to kuch nahi dikhta,
/// siwaaye opening unpaid ke ('Old Balance' badge).
class UdhaarBadge extends StatelessWidget {
  const UdhaarBadge({super.key, required this.summary});

  final KhataSummary summary;

  @override
  Widget build(BuildContext context) {
    final age = summary.age;
    final String text;
    final Color fg, bg;
    if (age != UdhaarAge.none) {
      text = age.label(summary.udhaarDays);
      fg = age.color;
      bg = age.background;
    } else if (summary.hasDue && summary.oldestUnpaidIsOpening) {
      text = 'Old Balance / پرانا بقایا';
      fg = UdhaarAge.fortnight.color;
      bg = UdhaarAge.fortnight.background;
    } else {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _SmallIconButton extends StatelessWidget {
  const _SmallIconButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.background = _goldSoft,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final Widget child;
  final Color background;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: SizedBox(width: 42, height: 42, child: Center(child: child)),
      ),
    ),
  );
}

/// Home-page style customer box: naam, WhatsApp, rate, total kg,
/// baqaya/advance, udhaar badge, chhote icon buttons (+ doodh, Rs).
class KhataBox extends StatelessWidget {
  const KhataBox({
    super.key,
    required this.summary,
    this.onTap,
    this.onAddMilk,
    this.onReceivePayment,
    this.onWhatsApp,
    this.motionIndex = 0,
  });

  final KhataSummary summary;
  final VoidCallback? onTap;

  /// '+ doodh' chhota icon button.
  final VoidCallback? onAddMilk;

  /// 'Rs' payment chhota icon button.
  final VoidCallback? onReceivePayment;

  /// WhatsApp icon button (phone ho tab hi dikhta hai).
  final VoidCallback? onWhatsApp;
  final int motionIndex;

  @override
  Widget build(BuildContext context) {
    final c = summary.customer;
    final advance = summary.isAdvance;
    return MotionIn(
      index: motionIndex,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: _goldSoft,
                      child: Text(
                        c.name.isEmpty
                            ? '?'
                            : c.name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: _green,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                            ),
                          ),
                          Text(
                            [
                              if (c.phone.isNotEmpty) c.phone,
                              'Rate / ریٹ ${khataFmtRs(c.rate)}/kg',
                              if (c.paused) 'PAUSED / چھٹی',
                              if (customerArchived(c)) 'Archived / محفوظ',
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    UdhaarBadge(summary: summary),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Milk / کل دودھ',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _muted,
                            ),
                          ),
                          AnimatedValue(
                            khataFmtKg(summary.totalMilkKg),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: _green,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            advance
                                ? 'Advance / ایڈوانس'
                                : 'Balance Due / بقایا',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: advance ? _advanceGreen : _muted,
                            ),
                          ),
                          AnimatedValue(
                            khataFmtRs(
                              advance ? summary.advanceAmount : summary.balance,
                            ),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: advance
                                  ? _advanceGreen
                                  : (summary.hasDue ? _dueRed : _ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onWhatsApp != null && c.phone.isNotEmpty) ...[
                      _SmallIconButton(
                        tooltip: 'WhatsApp / واٹس ایپ',
                        onPressed: onWhatsApp,
                        background: const Color(0xFFE6F4EA),
                        child: const Icon(
                          Icons.chat,
                          color: Color(0xFF128C4B),
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    if (onAddMilk != null) ...[
                      _SmallIconButton(
                        tooltip: 'Add Milk / دودھ شامل کریں',
                        onPressed: onAddMilk,
                        child: const Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(Icons.local_drink, color: _green, size: 22),
                            Positioned(
                              right: -7,
                              top: -7,
                              child: Icon(Icons.add, color: _gold, size: 15),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    if (onReceivePayment != null)
                      _SmallIconButton(
                        tooltip: 'Receive Payment / ادائیگی وصول',
                        onPressed: onReceivePayment,
                        child: const Text(
                          'Rs',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: _green,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ek date ka hisaab box: line 1 doodh (kg + raqam), dahi alag line
/// (ho to), line 2 payment; baqaya/advance side par. Har line tap
/// ho sakti hai (edit ke liye callbacks).
class DateHisaabBox extends StatelessWidget {
  const DateHisaabBox({
    super.key,
    required this.hisaab,
    this.onTap,
    this.onMilkTap,
    this.onDahiTap,
    this.onPaymentTap,
    this.motionIndex = 0,
  });

  final DateHisaab hisaab;
  final VoidCallback? onTap;
  final VoidCallback? onMilkTap;
  final VoidCallback? onDahiTap;
  final VoidCallback? onPaymentTap;
  final int motionIndex;

  Widget _line({
    required IconData icon,
    required String label,
    required String value,
    String? sub,
    VoidCallback? onTap,
    Color valueColor = _ink,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: _green),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  if (sub != null && sub.isNotEmpty)
                    Text(
                      sub,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _muted,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: valueColor,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.edit_outlined, size: 16, color: _muted),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = hisaab;
    final advance = h.isAdvanceAfter;
    return MotionIn(
      index: motionIndex,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_month, size: 18, color: _gold),
                    const SizedBox(width: 6),
                    Text(
                      h.date,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: _green,
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          advance ? 'Advance / ایڈوانس' : 'Balance / بقایا',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: advance ? _advanceGreen : _muted,
                          ),
                        ),
                        AnimatedValue(
                          khataFmtRs(
                            advance ? -h.balanceAfter : h.balanceAfter,
                          ),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: advance ? _advanceGreen : _ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 14, color: _border),
                // Line 1: doodh
                _line(
                  icon: Icons.local_drink,
                  label: 'Milk Received / دودھ ملا',
                  value: h.hasMilk
                      ? '${khataFmtKg(h.milkKg)} • ${khataFmtRs(h.milkAmount)}'
                      : '${khataFmtKg(0)} • ${khataFmtRs(0)}',
                  valueColor: h.hasMilk ? _green : _muted,
                  onTap: onMilkTap,
                ),
                // Dahi alag line (sirf ho to)
                if (h.hasDahi)
                  _line(
                    icon: Icons.icecream,
                    label: 'Yogurt / دہی',
                    value:
                        '${khataFmtKg(h.dahiKg)} • ${khataFmtRs(h.dahiAmount)}',
                    valueColor: _green,
                    onTap: onDahiTap,
                  ),
                // Line 2: payment
                _line(
                  icon: Icons.payments,
                  label: 'Payment Received / ادائیگی وصول',
                  sub: h.hasPayment ? h.payModeLabels.join(', ') : null,
                  value: khataFmtRs(h.paymentAmount),
                  valueColor: h.hasPayment ? _advanceGreen : _muted,
                  onTap: onPaymentTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
