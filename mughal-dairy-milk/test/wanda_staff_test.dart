import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/store.dart';
import 'package:mughal_dairy_milk/report.dart';

void main() {
  test('wanda stock aur low alert', () {
    final s = DairyStore();
    s.entries = [
      DairyEntry(id: '1', date: '2026-12-10', type: EType.wandaIn, qty: 500, rate: 120),
      DairyEntry(id: '2', date: '2026-12-11', type: EType.wandaOut, qty: 450),
    ];
    expect(s.wandaStock('2026-12-11'), 50);
    expect(s.wandaLow('2026-12-11'), isTrue);
    s.wandaLowKg = 10;
    expect(s.wandaLow('2026-12-11'), isFalse);
  });

  test('staff attendance salary advance balance', () {
    final s = DairyStore();
    s.staff = [Staff(id: 'a', name: 'Ali', monthlySalary: 30000)];
    s.entries = [
      DairyEntry(id: '1', date: '2026-12-01', type: EType.attendance, qty: 1, dest: 'present', customerId: 'a'),
      DairyEntry(id: '2', date: '2026-12-02', type: EType.attendance, qty: 0.5, dest: 'half', customerId: 'a'),
      DairyEntry(id: '3', date: '2026-12-03', type: EType.staffAdvance, amount: 500, customerId: 'a'),
      DairyEntry(id: '4', date: '2026-12-04', type: EType.staffSalary, amount: 500, customerId: 'a'),
    ];
    expect(s.staffPresentDays('a', '2026-12'), 1.5);
    expect(s.staffEarned('a', '2026-12'), 1500);
    expect(s.staffPaid('a', '2026-12'), 1000);
    expect(s.staffBalance('a', '2026-12'), 500);
    expect(buildDailyReport(s, '2026-12-04'), contains('Staff Ali'));
    expect(buildDailyReport(s, '2026-12-04'), contains('Wanda Stock'));
  });

  test('backup staff wanda roundtrip', () {
    final s = DairyStore();
    s.staff = [Staff(id: 'a', name: 'Ali', monthlySalary: 30000)];
    s.wandaLowKg = 80;
    final t = DairyStore();
    expect(t.importBackupJson(s.exportBackupJson()), isTrue);
    expect(t.staff.single.name, 'Ali');
    expect(t.wandaLowKg, 80);
  });
}
