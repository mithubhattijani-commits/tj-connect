import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mughal_dairy_milk/assistant_parser.dart';
import 'package:mughal_dairy_milk/store.dart';

void main() {
  final customers = [
    const AssistantCustomer(id: 'c1', name: 'Ahmed', rate: 170),
  ];

  test('Jaani shop one English number', () {
    final c = parseAssistantCommand(
      'شاپ ون صبح بیس کلو دودھ آیا',
      customers: customers,
    );
    expect(c.intent, AssistantIntent.chillerOut);
    expect(c.shop, 1);
    expect(c.qtyKg, 20);
    expect(c.dest, 'shop1');
  });

  test('Jaani naam wala customer khata, shop sale nahi', () {
    final c = parseAssistantCommand(
      'احمد کو پانچ کلو دودھ دیا',
      customers: customers,
    );
    expect(c.intent, AssistantIntent.khataSale);
    expect(c.customerId, 'c1');
    expect(c.qtyKg, 5);
    expect(c.rate, 170);
  });

  test('Jaani saadhe paanch kilo', () {
    final c = parseAssistantCommand(
      'احمد کو ساڑھے پانچ کلو دودھ دیا',
      customers: customers,
    );
    expect(c.qtyKg, 5.5);
  });

  test('Jaani wanda khareeda aur khilaya', () {
    final buy = parseAssistantCommand('ونڈا سو کلو لیا');
    expect(buy.intent, AssistantIntent.wandaIn);
    expect(buy.qtyKg, 100);
    final use = parseAssistantCommand('آج ونڈا بیس کلو کھلایا');
    expect(use.intent, AssistantIntent.wandaOut);
    expect(use.qtyKg, 20);
  });

  test('sync merge: do mobiles ki entries union, delete tombstone', () {
    final a = DairyStore();
    a.entries = [
      DairyEntry(id: 'e1', date: '2026-12-11', type: 'farm', qty: 50),
    ];
    a.customers = [Customer(id: 'c1', name: 'Ahmed')];
    final b = DairyStore();
    b.entries = [
      DairyEntry(id: 'e2', date: '2026-12-11', type: 'shopSale', qty: 20),
      DairyEntry(id: 'e1', date: '2026-12-11', type: 'farm', qty: 50),
    ];
    b.deletedIds = {'e1': '2026-12-11T10:00:00'};
    a.mergeRemote(b.exportSyncJson());
    expect(a.entries.map((e) => e.id), ['e2']);
    // Khaali mobile populated ko wipe nahi karta.
    final empty = DairyStore();
    empty.mergeRemote(a.exportSyncJson());
    expect(empty.entries.length, 1);
    a.mergeRemote(empty.exportSyncJson());
    expect(a.entries.length, 1);
  });

  test('purana save data update ke baad mehfooz rehta hai', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'mughal_dairy_v1': jsonEncode({
        'entries': [
          {
            'id': 'old1',
            'date': '2026-12-10',
            'type': 'khataSale',
            'qty': 5,
            'rate': 170,
            'customerId': 'c1',
          },
        ],
        'customers': [
          {'id': 'c1', 'name': 'Ahmed', 'rate': 170},
        ],
        'staff': [],
        'whatsappNumber': '923090808180',
        'reportWhatsappNumber': '923085270907',
        'defaultRate': 180,
      }),
    });
    final store = DairyStore();
    await store.load();
    expect(store.entries.length, 1);
    expect(store.customers.single.name, 'Ahmed');
    // Sync merge khaali cloud se purana data nahi urata.
    store.mergeRemote(DairyStore().exportSyncJson());
    expect(store.entries.length, 1);
    expect(store.customers.length, 1);
  });
}
