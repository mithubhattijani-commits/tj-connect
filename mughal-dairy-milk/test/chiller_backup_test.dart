import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/report.dart';
import 'package:mughal_dairy_milk/store.dart';

void main() {
  test('chiller teen waqt in/out total aur report', () {
    final s = DairyStore();
    DairyEntry e(String type, String session, double qty, [String? dest]) =>
        DairyEntry(
          id: '$type-$session-$qty',
          date: '2026-12-11',
          type: type,
          qty: qty,
          session: session,
          dest: dest,
        );
    s.entries = [
      e(EType.chillerIn, 'subah', 50),
      e(EType.chillerIn, 'dopahar', 30),
      e(EType.chillerIn, 'shaam', 20),
      e(EType.chillerOut, 'subah', 40, 'shop1'),
      e(EType.chillerOut, 'dopahar', 25, 'shop2'),
      e(EType.chillerOut, 'shaam', 10, 'khata'),
    ];
    expect(s.chillerIn('2026-12-11'), 100);
    expect(s.chillerOut('2026-12-11'), 75);
    expect(s.chillerBalance('2026-12-11'), 25);
    final r = buildDailyReport(s, '2026-12-11');
    expect(r, contains('Chiller IN: Morning 50.0 kg, Afternoon 30.0 kg'));
    expect(r, contains('Chiller OUT: Morning 40.0 kg, Afternoon 25.0 kg'));
  });

  test('backup export restore saara record', () {
    final s = DairyStore()
      ..entries = [
        DairyEntry(
          id: '1',
          date: '2026-12-11',
          type: EType.chillerIn,
          qty: 10,
          session: 'dopahar',
        ),
      ]
      ..customers = [Customer(id: 'c1', name: 'Ali')];
    final restored = DairyStore();
    expect(restored.importBackupJson(s.exportBackupJson()), isTrue);
    expect(restored.entries.single.session, 'dopahar');
    expect(restored.customers.single.name, 'Ali');
    expect(restored.importBackupJson('junk'), isFalse);
  });
}
