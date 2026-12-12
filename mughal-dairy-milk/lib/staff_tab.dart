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
// (type expense, dest 'farm', id = entryId+'-expense', refId = entryId)
// taake kharcha farm hisab mein aaye. Entry tile tap = edit dialog
// (amount/date/note ya attendance status/date) via store.updateEntry;
// mirror expense bhi saath update/delete hota hai. Purani entries ka
// mirror random id par tha: woh sirf tab chhoota hai jab amount+date+
// staff se exactly ek match mile (warna note snackbar mein).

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
                  _smallBtn(
                    Icons.person_add,
                    'Add Staff\nعملہ شامل',
                    filled: true,
                    onTap: () => _showStaffDialog(context),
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
                visualDensity: VisualDensity.compact,
                tooltip: 'Edit / تبدیل کریں',
                icon: const Icon(Icons.edit_outlined, size: 20, color: _green),
                onPressed: () => _showStaffDialog(context, existing: s),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Delete / ختم کریں',
                icon: const Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: Colors.red,
                ),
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
          if (_attendanceCount(s.id, date) > 1) ...[
            const SizedBox(height: 8),
            Text(
              'Warning: attendance marked '
              '${_attendanceCount(s.id, date)} times today — '
              'edit/delete extra entries below so days are not '
              'double-counted.\n'
              'خبردار: آج حاضری ${_attendanceCount(s.id, date)} بار لگی ہے — '
              'نیچے سے اضافی انٹری تبدیل/حذف کریں تاکہ دن دو بار نہ گنے جائیں۔',
              style: const TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _smallBtn(
                Icons.fact_check_outlined,
                'Attendance\nحاضری',
                filled: false,
                onTap: () => _showAttendanceDialog(context, s),
              ),
              _smallBtn(
                Icons.payments_outlined,
                'Advance\nایڈوانس',
                filled: false,
                onTap: () => _showMoneyDialog(context, s, isAdvance: true),
              ),
              _smallBtn(
                Icons.account_balance_wallet,
                'Salary Pay\nتنخواہ',
                filled: true,
                onTap: () => _showMoneyDialog(context, s, isAdvance: false),
              ),
            ],
          ),
          ..._entriesList(context, s, month),
        ],
      ),
    );
  }

  Widget _smallBtn(
    IconData icon,
    String label, {
    required bool filled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: 84,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: filled ? _green : _goldSoft.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _gold, width: 1.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: filled ? _gold : _green),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                height: 1.15,
                fontWeight: FontWeight.w800,
                color: filled ? Colors.white : _green,
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _attendanceCount(String staffId, String d) => store.entries
      .where(
        (e) =>
            e.date == d &&
            e.type == EType.attendance &&
            e.customerId == staffId,
      )
      .length;

  /// Is month ki staff entries (advance/salary/attendance), nayi pehle.
  /// Tile tap = edit, chhote edit/delete icon buttons.
  List<Widget> _entriesList(BuildContext context, Staff s, String month) {
    final list =
        store.entries
            .where(
              (e) =>
                  e.customerId == s.id &&
                  e.date.startsWith(month) &&
                  (e.type == EType.staffAdvance ||
                      e.type == EType.staffSalary ||
                      e.type == EType.attendance),
            )
            .toList()
          ..sort((a, b) {
            final d = b.date.compareTo(a.date);
            return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
          });
    if (list.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      const Text(
        'This Month Entries / اس مہینے کی انٹریز '
        '(tap to edit / تبدیل کے لیے دبائیں)',
        style: TextStyle(fontWeight: FontWeight.w800, color: _green),
      ),
      for (final e in list) _entryTile(context, s, e),
    ];
  }

  Widget _entryTile(BuildContext context, Staff s, DairyEntry e) {
    final (icon, title) = switch (e.type) {
      EType.staffAdvance => (
        Icons.payments_outlined,
        'Advance / ایڈوانس  ${_rs(e.total)}',
      ),
      EType.staffSalary => (
        Icons.account_balance_wallet,
        'Salary / تنخواہ  ${_rs(e.total)}',
      ),
      _ => (
        Icons.fact_check_outlined,
        'Attendance / حاضری  ${_statusLabel(e.dest ?? '')} '
            '(${_days(e.qty)} day / دن)',
      ),
    };
    final sub = [
      e.date,
      if (e.note.trim().isNotEmpty && e.type != EType.attendance) e.note.trim(),
    ].join(' • ');
    // Material: staff box ke safed DecoratedBox ke andar ListTile ka
    // ink splash/assert theek rahe.
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        onTap: () => _editEntry(context, s, e),
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: _goldSoft,
          child: Icon(icon, size: 16, color: _green),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(
          sub,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Edit / تبدیل کریں',
              icon: const Icon(Icons.edit_outlined, size: 20, color: _green),
              onPressed: () => _editEntry(context, s, e),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Delete / حذف کریں',
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: Colors.red,
              ),
              onPressed: () => _confirmDeleteEntry(context, s, e),
            ),
          ],
        ),
      ),
    );
  }

  void _editEntry(BuildContext context, Staff s, DairyEntry e) {
    if (e.type == EType.attendance) {
      _showAttendanceDialog(context, s, existing: e);
    } else {
      _showMoneyDialog(
        context,
        s,
        isAdvance: e.type == EType.staffAdvance,
        existing: e,
      );
    }
  }

  /// Advance/salary ka mirror farm-expense. Nayi entries: id
  /// `'<id>-expense'` ya refId. Purani: amount+date+staff+note-prefix se
  /// exactly ek match ho tab hi (ambiguous ho to null, galat expense
  /// nahi chhoona).
  DairyEntry? _mirrorOf(DairyEntry e) {
    for (final x in store.entries) {
      if (x.id == '${e.id}-expense' || x.refId == e.id) return x;
    }
    final prefix = e.type == EType.staffAdvance
        ? 'Staff Advance'
        : 'Staff Salary';
    final matches = store.entries
        .where(
          (x) =>
              x.type == EType.expense &&
              x.dest == 'farm' &&
              x.customerId == e.customerId &&
              x.date == e.date &&
              x.total == e.total &&
              x.note.startsWith(prefix),
        )
        .toList();
    return matches.length == 1 ? matches.single : null;
  }

  DairyEntry _copy(
    DairyEntry e, {
    String? id,
    String? refId,
    String? date,
    double? qty,
    double? amount,
    String? dest,
    String? note,
  }) => DairyEntry(
    id: id ?? e.id,
    date: date ?? e.date,
    type: e.type,
    qty: qty ?? e.qty,
    rate: e.rate,
    amount: amount ?? e.amount,
    shop: e.shop,
    customerId: e.customerId,
    dest: dest ?? e.dest,
    session: e.session,
    milkUsed: e.milkUsed,
    note: note ?? e.note,
    createdAt: e.createdAt,
    updatedAt: e.updatedAt,
    payMode: e.payMode,
    refId: refId ?? e.refId,
  );

  void _confirmDeleteEntry(BuildContext context, Staff s, DairyEntry e) {
    final isMoney = e.type != EType.attendance;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Entry? / انٹری حذف کریں؟',
          style: TextStyle(color: _green, fontWeight: FontWeight.w800),
        ),
        content: Text(
          isMoney
              ? 'This entry (${_rs(e.total)}, ${e.date}) and its farm '
                    'expense will both be deleted.\n'
                    'یہ انٹری اور اس کا فارم خرچہ دونوں حذف ہو جائیں گے۔'
              : 'This attendance (${e.date}) will be deleted.\n'
                    'یہ حاضری انٹری حذف ہو جائے گی۔',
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
              final mirror = isMoney ? _mirrorOf(e) : null;
              store.deleteEntry(e.id);
              if (mirror != null) store.deleteEntry(mirror.id);
              Navigator.pop(ctx);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Entry deleted / انٹری حذف ہو گئی'),
                  action: SnackBarAction(
                    label: 'Undo / واپس',
                    // Naya id: purana delete-tombstone mein hai.
                    onPressed: () {
                      final nid = _newId();
                      store.addEntry(_copy(e, id: nid));
                      if (mirror != null) {
                        store.addEntry(
                          _copy(mirror, id: '$nid-expense', refId: nid),
                        );
                      }
                    },
                  ),
                ),
              );
            },
            child: const Text('Delete / حذف'),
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

  void _showAttendanceDialog(
    BuildContext context,
    Staff s, {
    DairyEntry? existing,
  }) {
    String entryDate = existing?.date ?? date;
    String? error;
    const options = <(String, double, String, IconData)>[
      ('present', 1, 'Present / حاضر', Icons.check_circle),
      ('half', 0.5, 'Half Day / آدھا دن', Icons.brightness_6),
      ('absent', 0, 'Absent / غیر حاضر', Icons.cancel),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          // Chuni hui date par pehle se lagi attendance (edit wali
          // entry khud nahi) — double count rokne ke liye.
          final others = store.entries
              .where(
                (e) =>
                    e.date == entryDate &&
                    e.type == EType.attendance &&
                    e.customerId == s.id &&
                    e.id != existing?.id,
              )
              .toList();
          final current =
              existing?.dest ?? (others.isEmpty ? null : others.first.dest);
          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Attendance / حاضری — ${s.name}'
                  : 'Edit Attendance / حاضری تبدیل کریں — ${s.name}',
              style: const TextStyle(
                color: _green,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EntryDateField(
                  date: entryDate,
                  onChanged: (d) => setSt(() {
                    entryDate = d;
                    error = null;
                  }),
                ),
                const SizedBox(height: 10),
                if (others.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      existing == null
                          ? 'Attendance already marked for this date '
                                '(${_statusLabel(others.first.dest ?? '')}). '
                                'Saving will replace it — days will not '
                                'be double-counted.\n'
                                'اس تاریخ کی حاضری پہلے سے لگی ہے۔ محفوظ کرنے '
                                'پر وہ بدل جائے گی، دن دو بار نہیں گنا جائے گا۔'
                          : 'Attendance already exists on this date. '
                                'Choose another date or delete that entry '
                                'first — one attendance per day.\n'
                                'اس تاریخ پر حاضری پہلے سے ہے۔ دوسری تاریخ '
                                'چنیں یا پہلے وہ انٹری حذف کریں۔',
                      style: const TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                for (final (status, qty, label, icon) in options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          if (existing != null && others.isNotEmpty) {
                            setSt(
                              () => error =
                                  'One attendance per day / '
                                  'ایک دن کی ایک ہی حاضری',
                            );
                            return;
                          }
                          if (existing != null) {
                            store.updateEntry(
                              _copy(
                                existing,
                                date: entryDate,
                                qty: qty,
                                dest: status,
                                note: _statusLabel(status),
                              ),
                            );
                          } else {
                            _saveAttendance(s, status, qty, entryDate);
                          }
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
                if (error != null)
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w700,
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
          );
        },
      ),
    );
  }

  void _saveAttendance(Staff s, String status, double qty, String entryDate) {
    // Ek date ki ek hi attendance: purani (chahe kitni bhi duplicate
    // hon) hata kar nayi lagao, warna present days double ginay jayenge.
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
    DairyEntry? existing,
  }) {
    final amountCtl = TextEditingController(
      text: existing == null ? '' : existing.total.toStringAsFixed(0),
    );
    final noteCtl = TextEditingController(text: existing?.note ?? '');
    String? error;
    String entryDate = existing?.date ?? date;
    final title = existing != null
        ? (isAdvance
              ? 'Edit Advance / ایڈوانس تبدیل کریں'
              : 'Edit Salary / تنخواہ تبدیل کریں')
        : (isAdvance ? 'Advance / ایڈوانس دیں' : 'Salary Pay / تنخواہ دیں');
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
                final mirrorNote =
                    '${isAdvance ? 'Staff Advance / عملہ ایڈوانس' : 'Staff Salary / عملہ تنخواہ'}: '
                    '${s.name}${note.isEmpty ? '' : ' - $note'}';
                var mirrorNote2 = '';
                if (existing != null) {
                  // Edit: asal entry + mirror expense dono update.
                  // Mirror pehle dhoondo (purani amount/date se match).
                  final mirror = _mirrorOf(existing);
                  store.updateEntry(
                    _copy(
                      existing,
                      date: entryDate,
                      amount: amount,
                      note: note,
                    ),
                  );
                  if (mirror != null) {
                    store.updateEntry(
                      _copy(
                        mirror,
                        date: entryDate,
                        amount: amount,
                        note: mirrorNote,
                      ),
                    );
                  } else {
                    mirrorNote2 =
                        ' (farm expense mirror not found — check '
                        'expenses / فارم خرچہ نہیں ملا، خرچے چیک کریں)';
                  }
                } else {
                  final id = _newId();
                  // Asal staff entry (hisab isi se banta hai).
                  store.addEntry(
                    DairyEntry(
                      id: id,
                      date: entryDate,
                      type: isAdvance ? EType.staffAdvance : EType.staffSalary,
                      amount: amount,
                      customerId: s.id,
                      note: note,
                      createdAt: now,
                    ),
                  );
                  // Mirror: farm expense, id/refId se linked.
                  store.addEntry(
                    DairyEntry(
                      id: '$id-expense',
                      date: entryDate,
                      type: EType.expense,
                      amount: amount,
                      customerId: s.id,
                      dest: 'farm',
                      note: mirrorNote,
                      createdAt: now,
                      refId: id,
                    ),
                  );
                }
                Navigator.pop(ctx);
                _snack(
                  context,
                  '${isAdvance ? 'Advance' : 'Salary'} '
                  '${existing != null ? 'updated / تبدیل ہو گیا' : 'saved / محفوظ ہو گیا'}: '
                  '${s.name} — ${_rs(amount)}$mirrorNote2',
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
