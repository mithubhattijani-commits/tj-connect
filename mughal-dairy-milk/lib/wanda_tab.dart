import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'date_field.dart';
import 'motion.dart';
import 'store.dart';

/// Wanda (cattle feed) stock card: purchase, daily usage, low-stock alert.
///
/// Contract with store.dart:
/// - EType.wandaIn = 'wandaIn', EType.wandaOut = 'wandaOut'
/// - DairyStore.wandaStock(date), wandaInQty(date), wandaOutQty(date),
///   wandaLow(date), wandaLowKg, setWandaLowKg(double)
///
/// Every purchase also writes a mirror expense entry (dest 'farm') so the
/// farm kharcha / profit hisaab includes wanda cost automatically. The
/// mirror entry id is purchaseId + '-expense' (refId = purchaseId);
/// editing/deleting the purchase updates/deletes the mirror too.
/// Entry tile tap = edit dialog (kg/amount/date) via store.updateEntry.
class WandaCard extends StatelessWidget {
  const WandaCard({super.key, required this.store, required this.date});

  final DairyStore store;
  final String date; // yyyy-MM-dd

  static const _green = Color(0xFF0B3D2E);
  static const _gold = Color(0xFFC9A227);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final stock = store.wandaStock(date);
        final low = store.wandaLow(date);
        final todayIn = store.wandaInQty(date);
        final todayOut = store.wandaOutQty(date);
        final today =
            store
                .onDate(date)
                .where(
                  (e) => e.type == EType.wandaIn || e.type == EType.wandaOut,
                )
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        return MotionIn(
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: low ? Colors.red.shade700 : _gold,
                width: low ? 2 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.grass, color: _green, size: 26),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Wanda (Feed) / ونڈا',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _green,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Low-stock alert level / کم اسٹاک الرٹ',
                        icon: const Icon(Icons.notifications_active_outlined),
                        color: _green,
                        onPressed: () => _thresholdDialog(context),
                      ),
                    ],
                  ),
                  if (low) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.shade700,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber, color: Colors.white),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Low Wanda Stock! Only ${_kg(stock)} left '
                              '(alert at ${_kg(store.wandaLowKg)}). '
                              'Buy more wanda.\n'
                              'ونڈا کم ہے! صرف ${_kg(stock)} باقی ہے، '
                              'مزید خریدیں۔',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Clickable stock box -> low-stock threshold edit.
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _thresholdDialog(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _green,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _gold, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Wanda Stock / موجودہ اسٹاک',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AnimatedValue(
                                  _kg(stock),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  'Alert at ${_kg(store.wandaLowKg)} • '
                                  'Tap to change / بدلنے کے لیے دبائیں',
                                  style: const TextStyle(
                                    color: _gold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.edit, color: _gold),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _miniBox(
                          'Today Purchase / آج خریداری',
                          _kg(todayIn),
                          Icons.add_shopping_cart,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _miniBox(
                          'Today Usage / آج استعمال',
                          _kg(todayOut),
                          Icons.outbox_outlined,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _smallBtn(
                        Icons.add_shopping_cart,
                        'Purchase\nخریداری',
                        filled: true,
                        onTap: () => _purchaseDialog(context),
                      ),
                      const SizedBox(width: 10),
                      _smallBtn(
                        Icons.outbox_outlined,
                        'Usage\nاستعمال',
                        filled: false,
                        onTap: () => _usageDialog(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    "Today's Wanda Entries / آج کی انٹریز",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _green,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (today.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No wanda entry today / آج کوئی ونڈا انٹری نہیں',
                        style: TextStyle(color: Colors.black54),
                      ),
                    )
                  else
                    ...today.map((e) => _entryTile(context, e)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _miniBox(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _gold.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(icon, color: _green, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AnimatedValue(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: _green,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _entryTile(BuildContext context, DairyEntry e) {
    final isIn = e.type == EType.wandaIn;
    final title = isIn
        ? 'Purchase / خریداری  +${_kg(e.qty)}'
        : 'Usage / استعمال  -${_kg(e.qty)}';
    final sub = <String>[
      if (isIn && e.rate > 0) '@ Rs ${_num(e.rate)}/kg = Rs ${_num(e.total)}',
      if (e.note.trim().isNotEmpty) e.note.trim(),
    ].join(' • ');
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      onTap: () => _editDialog(context, e),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: isIn ? _green : _gold,
        child: Icon(
          isIn ? Icons.arrow_downward : Icons.arrow_upward,
          size: 16,
          color: Colors.white,
        ),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
      subtitle: sub.isEmpty
          ? null
          : Text(sub, style: const TextStyle(fontWeight: FontWeight.w800)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Edit / تبدیل کریں',
            icon: const Icon(Icons.edit_outlined, size: 20, color: _green),
            onPressed: () => _editDialog(context, e),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Delete / حذف کریں',
            icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
            onPressed: () => _confirmDelete(context, e),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, DairyEntry e) async {
    final isIn = e.type == EType.wandaIn;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entry? / انٹری حذف کریں؟'),
        content: Text(
          isIn
              ? 'This wanda purchase (${_kg(e.qty)}) and its farm expense '
                    '(Rs ${_num(e.total)}) will both be deleted.\n'
                    'یہ خریداری اور اس کا فارم خرچہ دونوں حذف ہو جائیں گے۔'
              : 'This wanda usage (${_kg(e.qty)}) will be deleted.\n'
                    'یہ استعمال انٹری حذف ہو جائے گی۔',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel / منسوخ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete / حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    DairyEntry? mirror;
    for (final x in store.entries) {
      if (x.id == '${e.id}-expense' || x.refId == e.id) mirror = x;
    }
    store.deleteEntry(e.id);
    if (mirror != null) store.deleteEntry(mirror.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Entry deleted / انٹری حذف ہو گئی'),
        action: SnackBarAction(
          label: 'Undo / واپس',
          // Naya id: purana id delete-tombstone mein hai, sync use
          // dobara hata deta. Data wohi wapas aata hai.
          onPressed: () {
            final nid = _newId();
            store.addEntry(_copy(e, id: nid));
            if (mirror != null) {
              store.addEntry(_copy(mirror, id: '$nid-expense', refId: nid));
            }
          },
        ),
      ),
    );
  }

  /// Entry ki copy, kuch fields badal kar (id/refId/date/qty/rate/amount/note).
  DairyEntry _copy(
    DairyEntry e, {
    String? id,
    String? refId,
    String? date,
    double? qty,
    double? rate,
    double? amount,
    String? note,
  }) => DairyEntry(
    id: id ?? e.id,
    date: date ?? e.date,
    type: e.type,
    qty: qty ?? e.qty,
    rate: rate ?? e.rate,
    amount: amount ?? e.amount,
    shop: e.shop,
    customerId: e.customerId,
    dest: e.dest,
    session: e.session,
    milkUsed: e.milkUsed,
    note: note ?? e.note,
    createdAt: e.createdAt,
    updatedAt: e.updatedAt,
    payMode: e.payMode,
    refId: refId ?? e.refId,
  );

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
          color: filled ? _green : _gold.withValues(alpha: 0.15),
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

  /// Tile tap par edit: kg / amount (purchase) / date / note.
  /// store.updateEntry(entry) — mirror expense bhi saath update.
  Future<void> _editDialog(BuildContext context, DairyEntry e) async {
    final isIn = e.type == EType.wandaIn;
    final kgCtl = TextEditingController(text: _num(e.qty));
    final amtCtl = TextEditingController(text: _num(e.total));
    final noteCtl = TextEditingController(text: e.note);
    String? error;
    String entryDate = e.date;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(
            isIn
                ? 'Edit Purchase / خریداری تبدیل کریں'
                : 'Edit Usage / استعمال تبدیل کریں',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EntryDateField(
                  date: entryDate,
                  onChanged: (d) => setSt(() => entryDate = d),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: kgCtl,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [_decimalInput],
                  decoration: const InputDecoration(
                    labelText: 'Quantity (kg) / مقدار (کلو)',
                    suffixText: 'kg',
                  ),
                  onChanged: (_) => setSt(() => error = null),
                ),
                if (isIn) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: amtCtl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [_decimalInput],
                    decoration: const InputDecoration(
                      labelText: 'Total Amount (Rs) / کل رقم',
                      prefixText: 'Rs ',
                    ),
                    onChanged: (_) => setSt(() => error = null),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtl,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional) / نوٹ',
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
              style: FilledButton.styleFrom(backgroundColor: _green),
              onPressed: () {
                final kg = double.tryParse(kgCtl.text.trim()) ?? 0;
                final amount = isIn
                    ? (double.tryParse(amtCtl.text.trim()) ?? -1)
                    : 0.0;
                if (kg <= 0 || amount < 0) {
                  setSt(
                    () => error =
                        'Enter correct kg and amount / '
                        'درست کلو اور رقم لکھیں',
                  );
                  return;
                }
                final note = noteCtl.text.trim();
                final rate = isIn && kg > 0 ? amount / kg : e.rate;
                store.updateEntry(
                  _copy(
                    e,
                    date: entryDate,
                    qty: kg,
                    rate: rate,
                    amount: amount,
                    note: note,
                  ),
                );
                // Mirror farm expense bhi wohi kg/amount/date par.
                // (store.updateEntry refId mirror bhi karta hai; yeh
                // purani entries ke liye hai jin par refId nahi tha.)
                for (final x in store.entries.toList()) {
                  if (x.id == '${e.id}-expense' || x.refId == e.id) {
                    store.updateEntry(
                      _copy(
                        x,
                        date: entryDate,
                        qty: kg,
                        rate: rate,
                        amount: amount,
                        note:
                            'Wanda purchase ${_num(kg)} kg @ '
                            'Rs ${_num(rate)}/kg'
                            '${note.isEmpty ? '' : ' - $note'}',
                      ),
                    );
                  }
                }
                Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Entry updated / انٹری تبدیل ہو گئی'),
                    ),
                  );
                }
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
    _disposeLater([kgCtl, amtCtl, noteCtl]);
  }

  Future<void> _purchaseDialog(BuildContext context) async {
    final kgCtl = TextEditingController();
    final rateCtl = TextEditingController();
    final noteCtl = TextEditingController();
    String? error;
    String entryDate = date;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          final kg = double.tryParse(kgCtl.text.trim()) ?? 0;
          final rate = double.tryParse(rateCtl.text.trim()) ?? 0;
          final amount = kg * rate;
          return AlertDialog(
            title: const Text('Wanda Purchase / ونڈا خریداری'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EntryDateField(
                    date: entryDate,
                    onChanged: (d) => setSt(() => entryDate = d),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: kgCtl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [_decimalInput],
                    decoration: const InputDecoration(
                      labelText: 'Quantity (kg) / مقدار (کلو)',
                      suffixText: 'kg',
                    ),
                    onChanged: (_) => setSt(() => error = null),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: rateCtl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [_decimalInput],
                    decoration: const InputDecoration(
                      labelText: 'Rate per kg (Rs) / فی کلو ریٹ',
                      prefixText: 'Rs ',
                    ),
                    onChanged: (_) => setSt(() => error = null),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _gold.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Total Amount / کل رقم: Rs ${_num(amount)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _green,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtl,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional) / نوٹ',
                      hintText: 'e.g. supplier name / دکاندار کا نام',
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
                style: FilledButton.styleFrom(backgroundColor: _green),
                onPressed: () {
                  if (kg <= 0 || rate <= 0) {
                    setSt(
                      () => error =
                          'Enter correct kg and rate / '
                          'درست کلو اور ریٹ لکھیں',
                    );
                    return;
                  }
                  final id = _newId();
                  final note = noteCtl.text.trim();
                  final now = DateTime.now().toIso8601String();
                  store.addEntry(
                    DairyEntry(
                      id: id,
                      date: entryDate,
                      type: EType.wandaIn,
                      qty: kg,
                      rate: rate,
                      amount: amount,
                      dest: 'farm',
                      note: note,
                      createdAt: now,
                    ),
                  );
                  // Mirror expense so farm kharcha/profit hisaab is right.
                  store.addEntry(
                    DairyEntry(
                      id: '$id-expense',
                      date: entryDate,
                      type: EType.expense,
                      qty: kg,
                      rate: rate,
                      amount: amount,
                      dest: 'farm',
                      note:
                          'Wanda purchase ${_num(kg)} kg @ '
                          'Rs ${_num(rate)}/kg'
                          '${note.isEmpty ? '' : ' - $note'}',
                      createdAt: now,
                      refId: id,
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Save / محفوظ کریں'),
              ),
            ],
          );
        },
      ),
    );
    _disposeLater([kgCtl, rateCtl, noteCtl]);
  }

  Future<void> _usageDialog(BuildContext context) async {
    final kgCtl = TextEditingController();
    final noteCtl = TextEditingController();
    String? error;
    String entryDate = date;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          final kg = double.tryParse(kgCtl.text.trim()) ?? 0;
          final stock = store.wandaStock(date);
          final overStock = kg > stock;
          return AlertDialog(
            title: const Text('Wanda Usage / ونڈا استعمال'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EntryDateField(
                    date: entryDate,
                    onChanged: (d) => setSt(() => entryDate = d),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Current stock / موجودہ اسٹاک: ${_kg(stock)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: _green,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: kgCtl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [_decimalInput],
                    decoration: const InputDecoration(
                      labelText: 'Used today (kg) / آج استعمال (کلو)',
                      suffixText: 'kg',
                    ),
                    onChanged: (_) => setSt(() => error = null),
                  ),
                  if (overStock && kg > 0) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Warning: more than current stock. '
                      'Purchase entry may be missing.\n'
                      'خبردار: اسٹاک سے زیادہ ہے، خریداری انٹری شاید رہ گئی ہے۔',
                      style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtl,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional) / نوٹ',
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
                style: FilledButton.styleFrom(backgroundColor: _green),
                onPressed: () {
                  if (kg <= 0) {
                    setSt(
                      () => error = 'Enter correct quantity / درست مقدار لکھیں',
                    );
                    return;
                  }
                  store.addEntry(
                    DairyEntry(
                      id: _newId(),
                      date: entryDate,
                      type: EType.wandaOut,
                      qty: kg,
                      dest: 'farm',
                      note: noteCtl.text.trim(),
                      createdAt: DateTime.now().toIso8601String(),
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Save / محفوظ کریں'),
              ),
            ],
          );
        },
      ),
    );
    _disposeLater([kgCtl, noteCtl]);
  }

  Future<void> _thresholdDialog(BuildContext context) async {
    final ctl = TextEditingController(text: _num(store.wandaLowKg));
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Low-Stock Alert / کم اسٹاک الرٹ'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Show red alert when wanda stock goes below this level.\n'
                'اسٹاک اس حد سے کم ہو تو سرخ الرٹ دکھائیں۔',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [_decimalInput],
                decoration: const InputDecoration(
                  labelText: 'Alert level (kg) / الرٹ حد (کلو)',
                  suffixText: 'kg',
                ),
                onChanged: (_) => setSt(() => error = null),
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
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel / منسوخ'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _green),
              onPressed: () {
                final v = double.tryParse(ctl.text.trim());
                if (v == null || v < 0) {
                  setSt(() => error = 'Enter correct kg / درست کلو لکھیں');
                  return;
                }
                store.setWandaLowKg(v);
                Navigator.pop(ctx);
              },
              child: const Text('Save / محفوظ کریں'),
            ),
          ],
        ),
      ),
    );
    _disposeLater([ctl]);
  }
}

final _decimalInput = FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'));

int _idSeq = 0;
String _newId() => 'wanda-${DateTime.now().microsecondsSinceEpoch}-${_idSeq++}';

String _num(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

String _kg(double v) => '${_num(v)} kg';

/// Dialog exit animation khatam honay ke baad controllers dispose karo.
void _disposeLater(List<TextEditingController> ctls) {
  Future<void>.delayed(const Duration(milliseconds: 350), () {
    for (final c in ctls) {
      c.dispose();
    }
  });
}
