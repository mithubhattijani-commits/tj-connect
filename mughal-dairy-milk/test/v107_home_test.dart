import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/home_features.dart';
import 'package:mughal_dairy_milk/store.dart';

DairyEntry _e(String date, String type, String? session) => DairyEntry(
  id: '$date-$type-$session',
  date: date,
  type: type,
  qty: 10,
  session: session,
);

void main() {
  group('missSessions', () {
    const today = '2026-12-12';

    test('subah 11 se pehle kuch miss nahi', () {
      expect(missSessions([], today, 10, today: today), isEmpty);
      expect(missSessions([], today, 0, today: today), isEmpty);
    });

    test('11 baje subah miss, 16 par dopahar bhi, 21 par shaam bhi', () {
      expect(missSessions([], today, 11, today: today), ['subah']);
      expect(missSessions([], today, 15, today: today), ['subah']);
      expect(missSessions([], today, 16, today: today), ['subah', 'dopahar']);
      expect(missSessions([], today, 21, today: today), [
        'subah',
        'dopahar',
        'shaam',
      ]);
      expect(missSessions([], today, 23, today: today), [
        'subah',
        'dopahar',
        'shaam',
      ]);
    });

    test('farm/chillerIn entry session complete kar deti hai', () {
      final entries = [
        _e(today, EType.farm, 'subah'),
        _e(today, EType.chillerIn, 'dopahar'),
      ];
      expect(missSessions(entries, today, 22, today: today), ['shaam']);
    });

    test('chillerOut/sale se session complete NAHI hota', () {
      final entries = [
        _e(today, EType.chillerOut, 'subah'),
        _e(today, EType.shopSale, 'dopahar'),
        _e(today, EType.expense, 'shaam'),
      ];
      expect(missSessions(entries, today, 22, today: today), [
        'subah',
        'dopahar',
        'shaam',
      ]);
    });

    test('doosri date / bina session wali entry nahi ginti', () {
      final entries = [
        _e('2026-12-11', EType.farm, 'subah'),
        _e(today, EType.farm, null),
      ];
      expect(missSessions(entries, today, 12, today: today), ['subah']);
    });

    test('purani date: teeno due, ghanta jo bhi ho', () {
      expect(missSessions([], '2026-12-11', 6, today: today), [
        'subah',
        'dopahar',
        'shaam',
      ]);
      final entries = [_e('2026-12-11', EType.chillerIn, 'shaam')];
      expect(missSessions(entries, '2026-12-11', 6, today: today), [
        'subah',
        'dopahar',
      ]);
    });

    test('aane wali date: kuch miss nahi', () {
      expect(missSessions([], '2026-12-13', 23, today: today), isEmpty);
    });
  });

  group('widgets', () {
    Future<void> pump(WidgetTester t, Widget w) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: w)));
      await t.pump(const Duration(milliseconds: 600));
    }

    testWidgets('SmallIconButton: tap + kam az kam 48px target', (t) async {
      var taps = 0;
      await pump(
        t,
        Align(
          alignment: Alignment.topLeft,
          child: SmallIconButton(
            icon: Icons.chat,
            label: 'WhatsApp',
            urduLabel: 'واٹس ایپ',
            onTap: () => taps++,
          ),
        ),
      );
      final size = t.getSize(find.byType(SmallIconButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await t.tap(find.text('WhatsApp'));
      expect(taps, 1);
    });

    testWidgets('DashboardStrip: values + status dikhta hai', (t) async {
      await pump(
        t,
        const DashboardStrip(
          milkKg: 120,
          saleRs: 15000,
          cashRs: 9000,
          totalDueRs: 45000,
          chillerKg: 85.5,
          syncStatus: 'Synced',
          backupStatus: 'Drive backup: today',
        ),
      );
      expect(find.text('120 kg'), findsOneWidget);
      expect(find.text('Rs 15000'), findsOneWidget);
      expect(find.text('Rs 9000'), findsOneWidget);
      expect(find.text('Rs 45000'), findsOneWidget);
      expect(find.text('85.5 kg'), findsOneWidget);
      expect(find.text('Synced'), findsOneWidget);
      expect(find.text('Drive backup: today'), findsOneWidget);
    });

    testWidgets('FarmMenuPage: Wanda/Staff/Chiller callbacks', (t) async {
      final hit = <String>[];
      await t.pumpWidget(
        MaterialApp(
          home: FarmMenuPage(
            onWanda: () => hit.add('wanda'),
            onStaff: () => hit.add('staff'),
            onChiller: () => hit.add('chiller'),
            chillerSubtitle: 'Balance: 85 kg',
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Balance: 85 kg'), findsOneWidget);
      await t.tap(find.text('Wanda'));
      await t.tap(find.text('Staff'));
      await t.tap(find.text('Chiller'));
      expect(hit, ['wanda', 'staff', 'chiller']);
    });

    testWidgets('ShopMenuPage: Milk/Dahi callbacks', (t) async {
      final hit = <String>[];
      await t.pumpWidget(
        MaterialApp(
          home: ShopMenuPage(
            onMilk: () => hit.add('milk'),
            onDahi: () => hit.add('dahi'),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.text('Milk'));
      await t.tap(find.text('Yogurt'));
      expect(hit, ['milk', 'dahi']);
    });

    testWidgets(
      'EntryMissBanner: khaali par chhupa, chip tap session deta hai',
      (t) async {
        await pump(t, const EntryMissBanner(missed: []));
        expect(find.text('Entry Missing / انٹری رہ گئی'), findsNothing);

        String? tapped;
        await pump(
          t,
          EntryMissBanner(
            missed: const ['subah', 'shaam'],
            onTapSession: (s) => tapped = s,
          ),
        );
        expect(find.text('Entry Missing / انٹری رہ گئی'), findsOneWidget);
        await t.tap(find.text('Evening / شام'));
        expect(tapped, 'shaam');
      },
    );

    testWidgets('DayCloseCard: farq live + save callback', (t) async {
      double? actual;
      double? diff;
      String? note;
      await pump(
        t,
        DayCloseCard(
          expectedCash: 10000,
          onSave: (a, d, n) {
            actual = a;
            diff = d;
            note = n;
          },
        ),
      );
      expect(find.text('Rs 10000'), findsOneWidget);
      // Asal cash khaali: save band.
      final btn = find.byType(FilledButton);
      expect(t.widget<FilledButton>(btn).onPressed, isNull);

      await t.enterText(find.byType(TextField).first, '9500');
      await t.pump();
      expect(find.text('-Rs 500'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '500 udhaar gaya');
      await t.tap(btn);
      expect(actual, 9500);
      expect(diff, -500);
      expect(note, '500 udhaar gaya');
    });

    testWidgets('DayCloseCard: exact cash par farq Rs 0', (t) async {
      await pump(t, DayCloseCard(expectedCash: 8000, onSave: (_, _, _) {}));
      await t.enterText(find.byType(TextField).first, '8000');
      await t.pump();
      expect(find.text('Rs 0 (Exact / پورا)'), findsOneWidget);
    });
  });
}
