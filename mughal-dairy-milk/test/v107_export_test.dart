import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/drive_sync.dart';
import 'package:mughal_dairy_milk/export_features.dart';
import 'package:mughal_dairy_milk/store.dart';

DairyStore _store() {
  final s = DairyStore()..loaded = true;
  s.customers = [
    Customer(
      id: 'c1',
      name: 'Ali, "Bhai"',
      phone: '+923001234567',
      rate: 180,
      openingBalance: 500,
      dailyQty: 5,
    ),
    Customer(id: 'c2', name: '=Formula Khan', rate: 165),
  ];
  s.entries = [
    DairyEntry(
      id: 'e2',
      date: '2026-12-11',
      type: EType.payment,
      amount: 1000,
      customerId: 'c1',
      createdAt: '2026-12-11T18:00:00',
    ),
    DairyEntry(
      id: 'e1',
      date: '2026-12-10',
      type: EType.khataSale,
      qty: 5,
      rate: 180,
      customerId: 'c1',
      session: 'subah',
      createdAt: '2026-12-10T07:00:00',
    ),
    DairyEntry(
      id: 'e3',
      date: '2026-12-11',
      type: EType.khataSale,
      qty: 2.5,
      rate: 180,
      customerId: 'c1',
      note: 'extra, "special"\ndoodh',
      createdAt: '2026-12-11T07:00:00',
    ),
    DairyEntry(
      id: 'e4',
      date: '2026-12-11',
      type: EType.shopSale,
      qty: 10,
      rate: 200,
      shop: 2, // Shop 2 purani entry export mein rehni chahiye
      createdAt: '2026-12-11T09:00:00',
    ),
  ];
  return s;
}

void main() {
  group('entries CSV', () {
    test('BOM + CRLF + header, Excel-ready', () {
      final csv = buildEntriesCsv(_store().entries);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(utf8.encode(csv).sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(csv, contains('Date,Type,Session,Shop,Customer'));
      expect(csv, contains('\r\n'));
      expect(csv.endsWith('\r\n'), isTrue);
    });

    test('date order, Shop2 purani entry shaamil, amount plain number', () {
      final csv = buildEntriesCsv(
        _store().entries,
        customerName: (id) => id == 'c1' ? 'Ali' : '',
      );
      final lines = csv.trim().split('\r\n');
      expect(lines.length, 5); // header + 4
      expect(
        lines[1],
        startsWith('2026-12-10,khataSale,subah,,Ali,c1,,5,180,900'),
      );
      expect(csv, contains('shopSale,,2,')); // shop column mein 2
      expect(csv, contains(',10,200,2000,'));
    });

    test('comma/quote/newline note RFC-4180 quote hota hai', () {
      final csv = buildEntriesCsv(_store().entries);
      expect(csv, contains('"extra, ""special""\ndoodh"'));
    });

    test('range filter', () {
      final csv = buildEntriesCsv(
        _store().entries,
        fromDate: '2026-12-11',
        toDate: '2026-12-11',
      );
      expect(csv, isNot(contains('2026-12-10')));
      expect(csv.trim().split('\r\n').length, 4);
    });
  });

  group('customers CSV', () {
    test(
      'balance = opening + sale - payment; formula guard; phone mehfooz',
      () {
        final csv = buildCustomersCsv(_store(), upToDate: '2026-12-11');
        // Ali: opening 500 + 900 + 450 - 1000 = 850, milk 7.5, paid 1000
        expect(
          csv,
          contains('"Ali, ""Bhai""",+923001234567,180,5,500,7.5,1350,1000,850'),
        );
        // '=' se shuru naam Excel formula na bane
        expect(csv, contains("'=Formula Khan"));
      },
    );
  });

  group('suppliers CSV', () {
    test('balance = opening + purchase - payment, refId se link', () {
      final csv = buildSuppliersCsv(
        [
          {
            'id': 's1',
            'name': 'Wanda Wala',
            'phone': '03001234567',
            'kind': 'wanda',
            'openingBalance': 2000,
            'archived': false,
          },
          {'id': 's2', 'name': 'Purana Supplier', 'archived': true},
        ],
        [
          {
            'id': 'p1',
            'date': '2026-12-10',
            'type': 'supplierPurchase',
            'qty': 100,
            'rate': 90,
            'amount': 0,
            'refId': 's1',
          },
          {
            'id': 'p2',
            'date': '2026-12-11',
            'type': 'supplierPayment',
            'amount': 5000,
            'refId': 's1',
            'payMode': 'jazzcash',
          },
          {
            'id': 'p3',
            'date': '2026-12-11',
            'type': 'expense',
            'amount': 999,
            'refId': 's1', // mirror expense supplier balance mein nahi
          },
        ],
      );
      // 2000 + 9000 - 5000 = 6000
      expect(
        csv,
        contains('Wanda Wala,03001234567,wanda,2000,9000,5000,6000,no,s1'),
      );
      expect(csv, contains('Purana Supplier,,wanda,0,0,0,0,yes,s2'));
    });
  });

  group('customer statement', () {
    test('date-wise doodh/payment alag lines, chalta baqaya, totals', () {
      final s = _store();
      final text = buildCustomerStatement(
        s,
        s.customers.first,
        fromDate: '2026-12-10',
        toDate: '2026-12-11',
      );
      expect(text, contains('Customer Statement / گاہک کا حساب'));
      expect(text, contains('Opening Balance / پچھلا بقایا: Rs 500'));
      expect(text, contains('2026-12-10'));
      expect(text, contains('Milk / دودھ: 5 kg x Rs 180 = Rs 900'));
      // 2026-12-11: pehle doodh 450, phir payment 1000 (alag lines)
      final milkAt = text.indexOf('2.5 kg x Rs 180 = Rs 450');
      final payAt = text.indexOf('Payment Received / وصولی: Rs 1000');
      expect(milkAt, greaterThan(0));
      expect(payAt, greaterThan(milkAt));
      expect(text, contains('Total Milk / کل دودھ: 7.5 kg'));
      expect(text, contains('Total Amount / کل رقم: Rs 1350'));
      expect(text, contains('Total Paid / کل وصولی: Rs 1000'));
      expect(text, contains('Balance / بقایا: Rs 850'));
    });

    test('period se pehle ka baqaya opening mein aata hai', () {
      final s = _store();
      final text = buildCustomerStatement(
        s,
        s.customers.first,
        fromDate: '2026-12-11',
        toDate: '2026-12-11',
      );
      // 500 opening + 900 (10 Dec) = 1400
      expect(text, contains('Opening Balance / پچھلا بقایا: Rs 1400'));
      expect(text, contains('Balance / بقایا: Rs 850'));
    });

    test('khaali period par saaf message, crash nahi', () {
      final s = _store();
      final text = buildCustomerStatement(
        s,
        s.customers[1],
        fromDate: '2026-12-01',
        toDate: '2026-12-31',
      );
      expect(text, contains('No entries in this period'));
      expect(text, contains('Balance / بقایا: Rs 0'));
    });
  });

  group('supplier statement', () {
    test('purchase/payment alag, baqaya dena hai', () {
      final text = buildSupplierStatement(
        {'id': 's1', 'name': 'Wanda Wala', 'openingBalance': 2000},
        [
          {
            'date': '2026-12-10',
            'type': 'supplierPurchase',
            'qty': 100,
            'rate': 90,
            'amount': 0,
            'refId': 's1',
            'note': 'wanda',
          },
          {
            'date': '2026-12-11',
            'type': 'supplierPayment',
            'amount': 5000,
            'refId': 's1',
            'payMode': 'jazzcash',
          },
        ],
        toDate: '2026-12-31',
      );
      expect(text, contains('Supplier Statement / سپلائر کا حساب'));
      expect(text, contains('Purchase / خرید: 100 kg = Rs 9000 (wanda)'));
      expect(text, contains('Payment / ادائیگی: Rs 5000 (jazzcash)'));
      expect(text, contains('Balance / بقایا (dena hai): Rs 6000'));
    });
  });

  group('export files (share helpers)', () {
    test('file name, mime aur bytes tayyar hain', () {
      final s = _store();
      final entries = entriesExportFile(s);
      expect(
        entries.fileName,
        matches(r'^mughal-dairy-entries-\d{4}-\d{2}-\d{2}\.csv$'),
      );
      expect(entries.mimeType, 'text/csv');
      expect(entries.bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);

      final statement = customerStatementFile(s, s.customers.first);
      expect(statement.mimeType, 'text/plain');
      expect(
        statement.fileName,
        startsWith('mughal-dairy-statement-Ali-Bhai-'),
      );
      expect(statement.content, contains('Mughal Dairy Milk'));
    });
  });

  group('raat 12 baje backup schedule', () {
    test('nextMidnight hamesha agla 00:00 hai', () {
      expect(
        DriveSync.nextMidnight(DateTime(2026, 12, 12, 23, 59)),
        DateTime(2026, 12, 13),
      );
      expect(
        DriveSync.nextMidnight(DateTime(2026, 12, 12, 0, 0)),
        DateTime(2026, 12, 13),
      );
      // Mahina/saal badalna bhi sahi
      expect(
        DriveSync.nextMidnight(DateTime(2026, 12, 31, 12)),
        DateTime(2027, 1, 1),
      );
    });

    test('due: raat wala miss ho to subah due, aaj backup ho to nahi', () {
      final morning = DateTime(2026, 12, 13, 8);
      // Aakhri backup kal din mein: raat 12 wala miss -> due
      expect(
        DriveSync.isMidnightBackupDue(
          enabled: true,
          connected: true,
          lastBackupAt: DateTime(2026, 12, 12, 15),
          now: morning,
        ),
        isTrue,
      );
      // Aaj midnight ke baad backup ho chuka -> due nahi
      expect(
        DriveSync.isMidnightBackupDue(
          enabled: true,
          connected: true,
          lastBackupAt: DateTime(2026, 12, 13, 0, 1),
          now: morning,
        ),
        isFalse,
      );
      // Pehla backup baqi -> due
      expect(
        DriveSync.isMidnightBackupDue(
          enabled: true,
          connected: true,
          now: morning,
        ),
        isTrue,
      );
      // OFF ya connected nahi -> due nahi (reminder UI ka kaam)
      expect(
        DriveSync.isMidnightBackupDue(
          enabled: false,
          connected: true,
          now: morning,
        ),
        isFalse,
      );
      expect(
        DriveSync.isMidnightBackupDue(
          enabled: true,
          connected: false,
          now: morning,
        ),
        isFalse,
      );
    });
  });
}
