import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'date_field.dart';
import 'motion.dart';
import 'store.dart';

// Staff / عملہ card. Contract (store.dart):
//   Staff {id, name, phone, monthlySalary}
//   DairyStore.staff, addStaff / deleteStaff / updateStaff
//   EType.staffAdvance, EType.staffSalary, EType.attendance
//   staffPresentDays / staffPaid / staffAdvanceTotal /
//   staffEarned / staffBalance (id, monthPrefix)
// Har staff entry mein customerId = staffId.
// Advance aur Salary Pay ke saath farm expense mirror bhi banta hai
// (type expense, dest 'farm') taake kharcha farm hisab mein aaye.

const _green = Color(0xFF0B3D2E);
const _gold = Color(0xFFC9A227);
const _goldSoft = Color(0xFFF3E9C8);
const _ink = Color(0xFF17211A);
const _muted = Color(0xFF5B6B5F);
const _border = Color(0xFFE3DFCE);

String _rs(num v) => 'Rs ${v.toStringAsFixed(0)}';

String _days(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// "12,5" bhi chale; khaali/ghalat par null.
double? _parseNum(String t) => double.tryParse(t.trim().replaceAll(',', '.'));

int _idSeq = 0;
String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${_idSeq++}';

class StaffCard extends StatelessWidget {
  const StaffCard({super.key, required this.store, required this.date});

  final DairyStore store;

  /// yyyy-MM-dd (selected date; attendance isi date ki lagti hai).
  final String date;

  String get _month => date.length >= 7 ? date.substring(0, 7) : date;

  @override
  Widget build(BuildContext context) {
    final month = _month;
    final totalBalance = store.staff.fold<double>(
      0,
      (a, s) => a + store.staffBalance(s.id, month),
    );
    return MotionIn(
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.groups, color: _gold, size: 26),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Staff / عملہ',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _green,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _showStaffDialog(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.person_add, size: 18, color: _gold),
                    label: const Text('Add Staff / عملہ شامل کریں'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Month / مہینہ: $month  •  '
                'Total Balance / کل بقایا: ${_rs(totalBalance)}',
                style: const TextStyle(
                  color: _green,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              if (store.staff.isEmpty)
                const Text(
                  'No staff yet. Add a staff member. / '
                  'ابھی کوئی عملہ نہیں۔ نیا عملہ شامل کریں۔',
                  style: TextStyle(color: _muted),
                ),
              for (final s in store.staff) ...[
                _staffBox(context, s, month),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- Har staff ka box ----------------

  Widget _staffBox(BuildContext context, Staff s, String month) {
    final presentDays = store.staffPresentDays(s.id, month);
    final earned = store.staffEarned(s.id, month);
    final advance = store.staffAdvanceTotal(s.id, month);
    final paid = store.staffPaid(s.id, month);
    final balance = store.staffBalance(s.id, month);
    final todayStatus = _attendanceStatus(s.id);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: _goldSoft,
                child: Text(
                  s.name.trim().isEmpty
                      ? '?'
                      : s.name.trim().characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: _green,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    if (s.phone.trim().isNotEmpty)
                      Text(
                        'WhatsApp / واٹس ایپ: ${s.phone}',
                        style: const TextStyle(color: _muted, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit / تبدیل کریں',
                icon: const Icon(Icons.edit_outlined, color: _green),
                onPressed: () => _showStaffDialog(context, existing: s),
              ),
              IconButton(
                tooltip: 'Delete / ختم کریں',
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => _confirmDelete(context, s),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _stat('Monthly Salary / ماہانہ تنخواہ', _rs(s.monthlySalary)),
              _stat(
                'Present Days / حاضر دن',
                '${_days(presentDays)} days / دن',
              ),
              _stat('Earned / بنتی تنخواہ', _rs(earned)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _stat('Advance / ایڈوانس', _rs(advance)),
              _stat('Paid / ادا شدہ', _rs(paid)),
              _stat(
                'Balance / بقایا',
                _rs(balance),
                valueColor: balance < 0 ? Colors.red : _green,
              ),
            ],
          ),
          if (todayStatus != null) ...[
            const SizedBox(height: 8),
            Text(
              'Today Attendance / آج کی حاضری: ${_statusLabel(todayStatus)}',
              style: const TextStyle(
                color: _green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showAttendanceDialog(context, s),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _green,
                  side: const BorderSide(color: _green),
                ),
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: const Text('Attendance / حاضری'),
              ),
              FilledButton.icon(
                onPressed: () => _showMoneyDialog(context, s, isAdvance: true),
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _ink,
                ),
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: const Text('Advance / ایڈوانس دیں'),
              ),
              FilledButton.icon(
                onPressed: () => _showMoneyDialog(context, s, isAdvance: false),
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.account_balance_wallet, size: 18),
                label: const Text('Salary Pay / تنخواہ دیں'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, {Color valueColor = _ink}) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: _goldSoft.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedValue(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: valueColor,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
    'present' => 'Present / حاضر',
    'half' => 'Half Day / آدھا دن',
    'absent' => 'Absent / غیر حاضر',
    _ => status,
  };

  /// Is date par lagi hui attendance ka status, warna null.
  String? _attendanceStatus(String staffId) {
    String? status;
    for (final e in store.entries) {
      if (e.date == date &&
          e.type == EType.attendance &&
          e.customerId == staffId) {
        status = e.dest;
      }
    }
    return status;
  }

  void _snack(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------- Add / Edit staff ----------------

  void _showStaffDialog(BuildContext context, {Staff? existing}) {
    final nameCtl = TextEditingController(text: existing?.name ?? '');
    final phoneCtl = TextEditingController(text: existing?.phone ?? '');
    final salaryCtl = TextEditingController(
      text: existing == null ? '' : existing.monthlySalary.toStringAsFixed(0),
    );
    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(
            existing == null
                ? 'Add Staff / عملہ شامل کریں'
                : 'Edit Staff / عملہ تبدیل کریں',
            style: const TextStyle(color: _green, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtl,
                  textCapitalization: TextCapitalization.words,
                  decoration: _fieldDecoration('Name / نام'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: phoneCtl,
                  keyboardType: TextInputType.phone,
                  decoration: _fieldDecoration(
                    'WhatsApp Number / واٹس ایپ نمبر',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: salaryCtl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: _fieldDecoration(
                    'Monthly Salary Rs / ماہانہ تنخواہ',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel / منسوخ'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final name = nameCtl.text.trim();
                final phone = phoneCtl.text.trim();
                final salary = _parseNum(salaryCtl.text);
                final phoneDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
                if (name.isEmpty || salary == null || salary <= 0) {
                  setSt(
                    () => error =
                        'Enter name and correct salary / '
                        'نام اور درست تنخواہ لکھیں',
                  );
                  return;
                }
                if (phone.isNotEmpty && phoneDigits.length < 10) {
                  setSt(
                    () => error =
                        'Enter correct WhatsApp number / '
                        'درست واٹس ایپ نمبر لکھیں',
                  );
                  return;
                }
                final staff = Staff(
                  id: existing?.id ?? _newId(),
                  name: name,
                  phone: phone,
                  monthlySalary: salary,
                );
                if (existing == null) {
                  store.addStaff(staff);
                } else {
                  store.updateStaff(staff);
                }
                Navigator.pop(ctx);
                _snack(
                  context,
                  existing == null
                      ? 'Staff added / عملہ شامل ہو گیا: $name'
                      : 'Staff updated / عملہ تبدیل ہو گیا: $name',
                );
              },
              child: Text(
                existing == null ? 'Add / شامل کریں' : 'Save / محفوظ کریں',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- Attendance ----------------

  void _showAttendanceDialog(BuildContext context, Staff s) {
    String entryDate = date;
    final current = _attendanceStatus(s.id);
    const options = <(String, double, String, IconData)>[
      ('present', 1, 'Present / حاضر', Icons.check_circle),
      ('half', 0.5, 'Half Day / آدھا دن', Icons.brightness_6),
      ('absent', 0, 'Absent / غیر حاضر', Icons.cancel),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(
            'Attendance / حاضری — ${s.name}',
            style: const TextStyle(color: _green, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EntryDateField(
                date: entryDate,
                onChanged: (d) => setSt(() => entryDate = d),
              ),
              const SizedBox(height: 10),
              for (final (status, qty, label, icon) in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        _saveAttendance(s, status, qty, entryDate);
                        Navigator.pop(ctx);
                        _snack(
                          context,
                          'Attendance saved / حاضری لگ گئی: '
                          '${s.name} — ${_statusLabel(status)}',
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: current == status ? _gold : _green,
                        foregroundColor: current == status
                            ? _ink
                            : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: Icon(icon),
                      label: Text(
                        '$label  (${_days(qty)} day / دن)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel / منسوخ'),
            ),
          ],
        ),
      ),
    );
  }

  void _saveAttendance(Staff s, String status, double qty, String entryDate) {
    // Ek date ki ek hi attendance: purani hata kar nayi lagao,
    // warna present days double ginay jayenge.
    final old = store.entries
        .where(
          (e) =>
              e.date == entryDate &&
              e.type == EType.attendance &&
              e.customerId == s.id,
        )
        .map((e) => e.id)
        .toList();
    for (final id in old) {
      store.deleteEntry(id);
    }
    store.addEntry(
      DairyEntry(
        id: _newId(),
        date: entryDate,
        type: EType.attendance,
        qty: qty,
        customerId: s.id,
        dest: status,
        note: _statusLabel(status),
        createdAt: DateTime.now().toIso8601String(),
      ),
    );
  }

  // ---------------- Advance / Salary Pay ----------------

  void _showMoneyDialog(
    BuildContext context,
    Staff s, {
    required bool isAdvance,
  }) {
    final amountCtl = TextEditingController();
    final noteCtl = TextEditingController();
    String? error;
    String entryDate = date;
    final title = isAdvance
        ? 'Advance / ایڈوانس دیں'
        : 'Salary Pay / تنخواہ دیں';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(
            '$title — ${s.name}',
            style: const TextStyle(color: _green, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EntryDateField(
                  date: entryDate,
                  onChanged: (d) => setSt(() => entryDate = d),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountCtl,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: _fieldDecoration('Amount Rs / رقم'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: noteCtl,
                  decoration: _fieldDecoration('Note / نوٹ'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel / منسوخ'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final amount = _parseNum(amountCtl.text);
                if (amount == null || amount <= 0) {
                  setSt(() => error = 'Enter correct amount / درست رقم لکھیں');
                  return;
                }
                final note = noteCtl.text.trim();
                final now = DateTime.now().toIso8601String();
                // Asal staff entry (hisab isi se banta hai).
                store.addEntry(
                  DairyEntry(
                    id: _newId(),
                    date: entryDate,
                    type: isAdvance ? EType.staffAdvance : EType.staffSalary,
                    amount: amount,
                    customerId: s.id,
                    note: note,
                    createdAt: now,
                  ),
                );
                // Mirror: farm expense, taake kharcha farm hisab mein aaye.
                final mirrorNote =
                    '${isAdvance ? 'Staff Advance / عملہ ایڈوانس' : 'Staff Salary / عملہ تنخواہ'}: '
                    '${s.name}${note.isEmpty ? '' : ' - $note'}';
                store.addEntry(
                  DairyEntry(
                    id: _newId(),
                    date: entryDate,
                    type: EType.expense,
                    amount: amount,
                    customerId: s.id,
                    dest: 'farm',
                    note: mirrorNote,
                    createdAt: now,
                  ),
                );
                Navigator.pop(ctx);
                _snack(
                  context,
                  '${isAdvance ? 'Advance' : 'Salary'} saved / محفوظ ہو گیا: '
                  '${s.name} — ${_rs(amount)}',
                );
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- Delete ----------------

  void _confirmDelete(BuildContext context, Staff s) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Staff? / عملہ ختم کریں؟',
          style: TextStyle(color: _green, fontWeight: FontWeight.w800),
        ),
        content: Text(
          '${s.name} will be removed from the staff list. '
          'Old entries will stay in the record.\n'
          '${s.name} عملے کی فہرست سے ہٹ جائے گا۔ پرانی entries ریکارڈ میں رہیں گی۔',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel / منسوخ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              store.deleteStaff(s.id);
              Navigator.pop(ctx);
              _snack(context, 'Staff deleted / عملہ ختم ہو گیا: ${s.name}');
            },
            child: const Text('Delete / ختم کریں'),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(String label) => InputDecoration(
    labelText: label,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _green, width: 1.6),
    ),
  );
}
