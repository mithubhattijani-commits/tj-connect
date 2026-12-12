// v1.0.7 wanda/staff: entry tap-edit (kg/amount/date), delete+undo,
// small icon buttons, attendance double-count rok, mirror expense sync.
// NOTE: store.updateEntry(entry) + DairyEntry.updatedAt/payMode/refId
// doosre agent ke store contract se aayenge (V107_SPEC.md); woh land
// honay tak yeh test compile nahi hoga.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/staff_tab.dart';
import 'package:mughal_dairy_milk/store.dart';
import 'package:mughal_dairy_milk/wanda_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(DairyStore store, Widget child) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: AnimatedBuilder(animation: store, builder: (_, _) => child),
    ),
  ),
);

Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('wanda purchase tap-edit: kg/amount + mirror update', (t) async {
    final s = DairyStore();
    s.entries = [
      DairyEntry(
        id: 'w1',
        date: '2026-12-12',
        type: EType.wandaIn,
        qty: 500,
        rate: 120,
        amount: 60000,
        dest: 'farm',
      ),
      DairyEntry(
        id: 'w1-expense',
        date: '2026-12-12',
        type: EType.expense,
        qty: 500,
        rate: 120,
        amount: 60000,
        dest: 'farm',
        note: 'Wanda purchase 500 kg @ Rs 120/kg',
      ),
    ];
    await t.pumpWidget(_wrap(s, WandaCard(store: s, date: '2026-12-12')));
    await _pump(t);
    // Small icon buttons (Purchase/Usage), big long buttons nahi.
    expect(find.byIcon(Icons.add_shopping_cart), findsWidgets);
    expect(find.byIcon(Icons.outbox_outlined), findsWidgets);

    await t.tap(find.textContaining('+500 kg'));
    await _pump(t);
    expect(find.textContaining('Edit Purchase'), findsOneWidget);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), '400'); // kg
    await t.enterText(fields.at(1), '52000'); // amount
    await t.tap(find.text('Save / محفوظ کریں'));
    await _pump(t);

    final w = s.entries.firstWhere((e) => e.id == 'w1');
    expect(w.qty, 400);
    expect(w.total, 52000);
    expect(w.rate, 130);
    final mirror = s.entries.firstWhere((e) => e.id == 'w1-expense');
    expect(mirror.qty, 400);
    expect(mirror.total, 52000);
    expect(s.wandaStock('2026-12-12'), 400);
  });

  testWidgets('wanda delete confirm + undo wapas laata hai', (t) async {
    final s = DairyStore();
    s.entries = [
      DairyEntry(
        id: 'w1',
        date: '2026-12-12',
        type: EType.wandaIn,
        qty: 100,
        rate: 100,
        amount: 10000,
        dest: 'farm',
      ),
      DairyEntry(
        id: 'w1-expense',
        date: '2026-12-12',
        type: EType.expense,
        qty: 100,
        rate: 100,
        amount: 10000,
        dest: 'farm',
      ),
    ];
    await t.pumpWidget(_wrap(s, WandaCard(store: s, date: '2026-12-12')));
    await _pump(t);
    await t.tap(find.byIcon(Icons.delete_outline).first);
    await _pump(t);
    await t.tap(find.text('Delete / حذف'));
    await _pump(t);
    expect(s.entries, isEmpty);

    await t.tap(find.text('Undo / واپس'));
    await _pump(t);
    expect(s.entries.length, 2);
    expect(s.wandaStock('2026-12-12'), 100);
    // Naya id (purana tombstone mein hai), mirror refId naye id par.
    final w = s.entries.firstWhere((e) => e.type == EType.wandaIn);
    expect(w.id, isNot('w1'));
    final mirror = s.entries.firstWhere((e) => e.type == EType.expense);
    expect(mirror.refId, w.id);
  });

  testWidgets('staff advance edit: legacy mirror bhi update', (t) async {
    final s = DairyStore();
    s.staff = [Staff(id: 'a', name: 'Ali', monthlySalary: 30000)];
    s.entries = [
      DairyEntry(
        id: 'adv1',
        date: '2026-12-10',
        type: EType.staffAdvance,
        amount: 500,
        customerId: 'a',
      ),
      // Purani entry: mirror random id, refId nahi.
      DairyEntry(
        id: 'random9',
        date: '2026-12-10',
        type: EType.expense,
        amount: 500,
        customerId: 'a',
        dest: 'farm',
        note: 'Staff Advance / عملہ ایڈوانس: Ali',
      ),
    ];
    await t.pumpWidget(_wrap(s, StaffCard(store: s, date: '2026-12-12')));
    await _pump(t);
    await t.tap(find.textContaining('Advance / ایڈوانس  Rs 500'));
    await _pump(t);
    expect(find.textContaining('Edit Advance'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '800');
    await t.tap(find.text('Save / محفوظ کریں'));
    await _pump(t);

    expect(s.entries.firstWhere((e) => e.id == 'adv1').total, 800);
    expect(s.entries.firstWhere((e) => e.id == 'random9').total, 800);
    expect(s.staffAdvanceTotal('a', '2026-12'), 800);
  });

  testWidgets('attendance dobara lagane se double count nahi', (t) async {
    final s = DairyStore();
    s.staff = [Staff(id: 'a', name: 'Ali', monthlySalary: 30000)];
    s.entries = [
      DairyEntry(
        id: 'att1',
        date: '2026-12-12',
        type: EType.attendance,
        qty: 1,
        dest: 'present',
        customerId: 'a',
      ),
    ];
    await t.pumpWidget(_wrap(s, StaffCard(store: s, date: '2026-12-12')));
    await _pump(t);
    await t.tap(find.byIcon(Icons.fact_check_outlined).first);
    await _pump(t);
    // Pehle se lagi hai: replace warning dikhe.
    expect(find.textContaining('already marked'), findsOneWidget);
    await t.tap(find.textContaining('Half Day'));
    await _pump(t);

    final att = s.entries.where((e) => e.type == EType.attendance).toList();
    expect(att.length, 1);
    expect(att.single.qty, 0.5);
    expect(s.staffPresentDays('a', '2026-12'), 0.5);
  });

  testWidgets('duplicate attendance par warning dikhti hai', (t) async {
    final s = DairyStore();
    s.staff = [Staff(id: 'a', name: 'Ali', monthlySalary: 30000)];
    s.entries = [
      DairyEntry(
        id: 'att1',
        date: '2026-12-12',
        type: EType.attendance,
        qty: 1,
        dest: 'present',
        customerId: 'a',
      ),
      DairyEntry(
        id: 'att2',
        date: '2026-12-12',
        type: EType.attendance,
        qty: 1,
        dest: 'present',
        customerId: 'a',
      ),
    ];
    await t.pumpWidget(_wrap(s, StaffCard(store: s, date: '2026-12-12')));
    await _pump(t);
    expect(find.textContaining('double-counted'), findsOneWidget);
  });
}
