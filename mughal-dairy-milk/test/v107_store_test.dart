import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mughal_dairy_milk/store.dart';

Map<String, dynamic> oldV106Json() => {
  'entries': [
    {
      'id': 'e1',
      'date': '2026-12-10',
      'type': 'chillerOut',
      'qty': 63,
      'rate': 0,
      'amount': 0,
      'shop': 2,
      'dest': 'shop2',
      'session': 'dopahar',
      'note': '',
      'createdAt': '2026-12-10T13:00:00.000',
    },
    {
      'id': 'e2',
      'date': '2026-12-10',
      'type': 'khataSale',
      'qty': 5,
      'rate': 170,
      'customerId': 'c1',
    },
  ],
  'customers': [
    {'id': 'c1', 'name': 'Ahmed', 'phone': '03001234567', 'rate': 170},
  ],
  'staff': [
    {'id': 's1', 'name': 'Ali', 'monthlySalary': 30000},
  ],
  'wandaLowKg': 100,
  'whatsappNumber': '923090808180',
  'reportWhatsappNumber': '923085270907',
  'defaultRate': 180,
  'deletedIds': <String, String>{},
  'settingsUpdatedAt': '2026-12-10T10:00:00.000',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('purana v1.0.6 JSON load: shop2 entry mehfooz, naye defaults', () async {
    SharedPreferences.setMockInitialValues({
      DairyStore.dataKey: jsonEncode(oldV106Json()),
    });
    final store = DairyStore();
    await store.load();
    expect(store.entries.length, 2);
    // Shop2 purani entry delete/merge nahi hui.
    expect(store.entries.firstWhere((e) => e.id == 'e1').qty, 63);
    expect(store.entries.firstWhere((e) => e.id == 'e1').shop, 2);
    final e2 = store.entries.firstWhere((e) => e.id == 'e2');
    expect(e2.updatedAt, '');
    expect(e2.payMode, '');
    expect(e2.refId, isNull);
    expect(store.customers.single.archived, isFalse);
    expect(store.suppliers, isEmpty);
    expect(store.loadCorrupted, isFalse);
    // Anonymous device id generate ho gaya.
    expect(store.deviceId, startsWith('dev-'));
    expect(store.installCount, greaterThanOrEqualTo(1));
  });

  test(
    'migration copy: backup key mein purani copy, save par naya JSON',
    () async {
      final oldRaw = jsonEncode(oldV106Json());
      SharedPreferences.setMockInitialValues({DairyStore.dataKey: oldRaw});
      final store = DairyStore();
      await store.load();
      final p = await SharedPreferences.getInstance();
      // Load par hi purani achi copy backup mein mehfooz.
      expect(p.getString(DairyStore.backupKey), oldRaw);

      store.addEntry(
        DairyEntry(
          id: 'e3',
          date: '2026-12-12',
          type: EType.supplierPurchase,
          qty: 100,
          rate: 120,
          amount: 12000,
          refId: 'sup1',
          payMode: PayMode.jazzCash,
        ),
      );
      await store.flushSaves();
      // Backup ab bhi purani (migration se pehle wali) copy hai.
      expect(p.getString(DairyStore.backupKey), oldRaw);
      final saved =
          jsonDecode(p.getString(DairyStore.dataKey)!) as Map<String, dynamic>;
      expect(saved['suppliers'], isList);
      expect(saved['deviceId'], store.deviceId);
      final e3 = (saved['entries'] as List).firstWhere((e) => e['id'] == 'e3');
      expect(e3['refId'], 'sup1');
      expect(e3['payMode'], 'jazzcash');
      expect(e3['updatedAt'], isNotEmpty);

      // Reload: data + deviceId same rehta hai.
      final reloaded = DairyStore();
      await reloaded.load();
      expect(reloaded.entries.length, 3);
      expect(reloaded.deviceId, store.deviceId);
    },
  );

  test('corrupt load: wipe nahi, backup se recover, raw mehfooz', () async {
    final goodRaw = jsonEncode(oldV106Json());
    SharedPreferences.setMockInitialValues({
      DairyStore.dataKey: '{{{kharab json',
      DairyStore.backupKey: goodRaw,
    });
    final store = DairyStore();
    await store.load();
    expect(store.loadCorrupted, isTrue);
    expect(store.entries.length, 2); // backup se recover
    final p = await SharedPreferences.getInstance();
    expect(p.getString(DairyStore.corruptBackupKey), '{{{kharab json');
    // Main key load par wipe nahi hui.
    expect(p.getString(DairyStore.dataKey), '{{{kharab json');
    // Agli save par backup kharab copy se overwrite nahi hota.
    store.setDefaultRate(190);
    await store.flushSaves();
    expect(p.getString(DairyStore.backupKey), goodRaw);
    expect(p.getString(DairyStore.dataKey), contains('"defaultRate":190'));
  });

  test('corrupt load backup bhi na ho: khaali state, raw mehfooz', () async {
    SharedPreferences.setMockInitialValues({
      DairyStore.dataKey: 'not json at all',
    });
    final store = DairyStore();
    await store.load();
    expect(store.loadCorrupted, isTrue);
    expect(store.entries, isEmpty);
    final p = await SharedPreferences.getInstance();
    expect(p.getString(DairyStore.corruptBackupKey), 'not json at all');
    expect(p.getString(DairyStore.dataKey), 'not json at all');
  });

  test('edit 63 -> 62: mirror saath, sync merge newest jeete', () {
    final a = DairyStore();
    a.entries = [
      DairyEntry(
        id: 'w1',
        date: '2026-12-12',
        type: EType.wandaIn,
        qty: 63,
        rate: 120,
        amount: 63 * 120,
        dest: 'farm',
        note: 'supplier se',
        createdAt: '2026-12-12T09:00:00.000',
        updatedAt: '2026-12-12T09:00:00.000',
      ),
      DairyEntry(
        id: 'w1-expense',
        date: '2026-12-12',
        type: EType.expense,
        qty: 63,
        rate: 120,
        amount: 63 * 120,
        dest: 'farm',
        note: 'Wanda purchase 63 kg @ Rs 120/kg - supplier se',
        refId: 'w1',
        createdAt: '2026-12-12T09:00:00.000',
        updatedAt: '2026-12-12T09:00:00.000',
      ),
    ];
    // Doosra mobile purani 63 wali copy par hai.
    final b = DairyStore();
    b.mergeRemote(a.exportSyncJson());
    expect(b.entryById('w1')!.qty, 63);

    // Dopahar wali 63 kg entry edit karke 62 kar di.
    final ok = a.updateEntry(
      a.entryById('w1')!.copyWith(qty: 62, amount: 62 * 120),
    );
    expect(ok, isTrue);
    expect(a.entryById('w1')!.qty, 62);
    expect(
      a.entryById('w1')!.updatedAt.compareTo('2026-12-12T09:00:00.000'),
      greaterThan(0),
    );
    // Mirror expense saath update.
    final mirror = a.entryById('w1-expense')!;
    expect(mirror.qty, 62);
    expect(mirror.amount, 62 * 120);
    expect(mirror.note, contains('62 kg'));

    // Sync: b ko naya 62 mile, purana 63 wapas a par na aaye.
    b.mergeRemote(a.exportSyncJson());
    expect(b.entryById('w1')!.qty, 62);
    expect(b.entryById('w1-expense')!.qty, 62);
    a.mergeRemote(b.exportSyncJson());
    expect(a.entryById('w1')!.qty, 62);
  });

  test('delete undo: restoreEntry tombstone hata kar wapas', () {
    final a = DairyStore();
    a.addEntry(
      DairyEntry(id: 'e1', date: '2026-12-12', type: EType.farm, qty: 50),
    );
    final deleted = a.deleteEntry('e1');
    expect(deleted, isNotNull);
    expect(a.entries, isEmpty);
    expect(a.deletedIds.containsKey('e1'), isTrue);

    // Doosre mobile par tombstone gaya.
    final b = DairyStore();
    b.entries = [
      DairyEntry(
        id: 'e1',
        date: '2026-12-12',
        type: EType.farm,
        qty: 50,
        createdAt: '2026-12-12T08:00:00.000',
      ),
    ];
    b.mergeRemote(a.exportSyncJson());
    expect(b.entries, isEmpty);

    // Undo: entry wapas, tombstone gaya, sync par b par bhi wapas.
    expect(a.restoreEntry(deleted!), isTrue);
    expect(a.entries.single.qty, 50);
    expect(a.deletedIds.containsKey('e1'), isFalse);
    b.mergeRemote(a.exportSyncJson());
    expect(b.entries.single.id, 'e1');
    // Purana tombstone dobara merge ho to bhi entry na ude.
    final stale = DairyStore();
    stale.deletedIds = {'e1': '2026-12-12T08:30:00.000'};
    a.mergeRemote(stale.exportSyncJson());
    expect(a.entries.single.id, 'e1');
  });

  test('attendance double-count rok: same staff+date+session update', () {
    final s = DairyStore();
    s.addEntry(
      DairyEntry(
        id: 'a1',
        date: '2026-12-12',
        type: EType.attendance,
        qty: 1,
        customerId: 's1',
        dest: 'present',
        session: 'subah',
      ),
    );
    // Wahi attendance dobara (nayi id) -> duplicate nahi, update.
    s.addEntry(
      DairyEntry(
        id: 'a2',
        date: '2026-12-12',
        type: EType.attendance,
        qty: 0.5,
        customerId: 's1',
        dest: 'half',
        session: 'subah',
      ),
    );
    expect(s.entries.length, 1);
    expect(s.entries.single.id, 'a1');
    expect(s.entries.single.qty, 0.5);
    expect(s.staffPresentDays('s1', '2026-12'), 0.5);
    // Alag session allowed hai.
    s.addEntry(
      DairyEntry(
        id: 'a3',
        date: '2026-12-12',
        type: EType.attendance,
        qty: 0.5,
        customerId: 's1',
        dest: 'half',
        session: 'shaam',
      ),
    );
    expect(s.entries.length, 2);
    // Merge par bhi do mobiles ki same attendance ek reh jati hai.
    final other = DairyStore();
    other.entries = [
      DairyEntry(
        id: 'a9',
        date: '2026-12-12',
        type: EType.attendance,
        qty: 1,
        customerId: 's1',
        dest: 'present',
        session: 'subah',
        updatedAt: '2027-01-01T00:00:00.000',
      ),
    ];
    s.mergeRemote(other.exportSyncJson());
    final subah = s.entries.where(
      (e) => e.type == EType.attendance && e.session == 'subah',
    );
    expect(subah.length, 1);
    expect(subah.single.qty, 1); // newest jeeta
  });

  test('customer edit/archive/duplicate check', () {
    final s = DairyStore();
    s.addCustomer(
      Customer(id: 'c1', name: 'Ahmed Raza', phone: '03001234567', rate: 170),
    );
    // 92 wala format bhi wahi number hai.
    expect(
      s.findDuplicateCustomer(name: 'Koi Aur', phone: '923001234567')?.id,
      'c1',
    );
    expect(s.isDuplicateCustomer(name: ' ahmed   raza '), isTrue);
    expect(
      s.isDuplicateCustomer(
        name: 'Ahmed Raza',
        phone: '03001234567',
        excludeId: 'c1',
      ),
      isFalse,
    );
    expect(s.archiveCustomer('c1'), isTrue);
    expect(s.activeCustomers, isEmpty);
    expect(s.archivedCustomers.single.id, 'c1');
    // Edit par archived mehfooz rehta hai.
    s.editCustomer(s.customerById('c1')!.copyWith(rate: 180));
    expect(s.customerById('c1')!.archived, isTrue);
    expect(s.customerById('c1')!.rate, 180);
    expect(s.unarchiveCustomer('c1'), isTrue);
    expect(s.activeCustomers.single.id, 'c1');
  });

  test('supplier add/balance/archive + sync merge newest', () {
    final s = DairyStore();
    s.addSupplier(
      Supplier(id: 'sup1', name: 'Wanda Wala', openingBalance: 1000),
    );
    s.addEntry(
      DairyEntry(
        id: 'p1',
        date: '2026-12-12',
        type: EType.supplierPurchase,
        qty: 100,
        rate: 120,
        amount: 12000,
        refId: 'sup1',
      ),
    );
    s.addEntry(
      DairyEntry(
        id: 'p2',
        date: '2026-12-12',
        type: EType.supplierPayment,
        amount: 5000,
        refId: 'sup1',
        payMode: PayMode.bank,
      ),
    );
    expect(s.supplierBalance('sup1', '2026-12-12'), 1000 + 12000 - 5000);
    expect(s.duplicateSuppliers(name: 'wanda wala').single.id, 'sup1');

    final b = DairyStore();
    b.mergeRemote(s.exportSyncJson());
    expect(b.suppliers.single.name, 'Wanda Wala');
    expect(b.supplierBalance('sup1', '2026-12-12'), 8000);

    s.archiveSupplier('sup1');
    b.mergeRemote(s.exportSyncJson());
    expect(b.suppliers.single.archived, isTrue);
    expect(b.activeSuppliers, isEmpty);
  });

  test('settings har change par timestamp badalta hai', () {
    final s = DairyStore();
    s.settingsUpdatedAt = '2026-12-01T00:00:00.000';
    s.setWhatsapp('923001112233');
    final t1 = s.settingsUpdatedAt;
    expect(t1.compareTo('2026-12-01T00:00:00.000'), greaterThan(0));
    s.setReportWhatsapp('923004445566');
    expect(s.settingsUpdatedAt.compareTo(t1), greaterThan(0));
    final t2 = s.settingsUpdatedAt;
    s.setWandaLowKg(50);
    expect(s.settingsUpdatedAt.compareTo(t2), greaterThan(0));
    final t3 = s.settingsUpdatedAt;
    s.setDefaultRate(200);
    expect(s.settingsUpdatedAt.compareTo(t3), greaterThan(0));
  });

  test('validation warnings: duplicate/zyada/negative/future/chiller', () {
    final s = DairyStore();
    s.entries = [
      DairyEntry(
        id: 'in1',
        date: '2026-12-12',
        type: EType.chillerIn,
        qty: 100,
      ),
      DairyEntry(
        id: 'out1',
        date: '2026-12-12',
        type: EType.chillerOut,
        qty: 60,
        dest: 'shop1',
        session: 'subah',
      ),
    ];
    List<String> codes(DairyEntry e) => s
        .validateEntry(e, today: DateTime(2026, 12, 12))
        .map((w) => w.code)
        .toList();

    // Chiller balance 40 hai, 63 nikaalna warning.
    expect(
      codes(
        DairyEntry(
          id: 'x1',
          date: '2026-12-12',
          type: EType.chillerOut,
          qty: 63,
          dest: 'shop1',
          session: 'dopahar',
        ),
      ),
      contains('chillerOutOverBalance'),
    );
    // Edit par apni purani qty balance mein wapas gin-ti hai: 60 -> 62
    // balance (100) ke andar hai, warning nahi.
    expect(
      codes(
        DairyEntry(
          id: 'out1',
          date: '2026-12-12',
          type: EType.chillerOut,
          qty: 62,
          dest: 'shop1',
          session: 'subah',
        ),
      ),
      isNot(contains('chillerOutOverBalance')),
    );
    expect(
      codes(
        DairyEntry(id: 'x2', date: '2026-12-12', type: EType.farm, qty: -5),
      ),
      contains('negative'),
    );
    expect(
      codes(
        DairyEntry(id: 'x3', date: '2026-12-20', type: EType.farm, qty: 50),
      ),
      contains('futureDate'),
    );
    expect(
      codes(
        DairyEntry(id: 'x4', date: '2026-12-12', type: EType.farm, qty: 99999),
      ),
      contains('tooMuch'),
    );
    // Bilkul waisi hi entry duplicate warning.
    expect(
      codes(
        DairyEntry(
          id: 'x5',
          date: '2026-12-12',
          type: EType.chillerOut,
          qty: 60,
          dest: 'shop1',
          session: 'subah',
        ),
      ),
      contains('duplicate'),
    );
    // Theek entry par koi warning nahi.
    expect(
      codes(
        DairyEntry(id: 'x6', date: '2026-12-12', type: EType.farm, qty: 80),
      ),
      isEmpty,
    );
  });

  test('restore backup tombstone fix: restore sync par nahi udta', () {
    final s = DairyStore();
    s.entries = [
      DairyEntry(
        id: 'e1',
        date: '2026-12-10',
        type: EType.farm,
        qty: 50,
        createdAt: '2026-12-10T08:00:00.000',
      ),
    ];
    s.customers = [Customer(id: 'c1', name: 'Ahmed')];
    s.suppliers = [Supplier(id: 'sup1', name: 'Wanda Wala')];
    final backup = s.exportBackupJson();
    expect(backup, contains('suppliers'));
    expect(backup, isNot(contains('deviceId')));

    // Entry delete ho gayi, tombstone ban gaya.
    s.deleteEntry('e1');
    expect(s.entries, isEmpty);

    // Backup restore: entry wapas, tombstone gaya.
    expect(s.importBackupJson(backup), isTrue);
    expect(s.entries.single.id, 'e1');
    expect(s.deletedIds.containsKey('e1'), isFalse);
    expect(s.suppliers.single.id, 'sup1');

    // Doosre mobile ka purana tombstone merge ho to bhi restore bache.
    final other = DairyStore();
    other.deletedIds = {'e1': '2026-12-11T00:00:00.000'};
    s.mergeRemote(other.exportSyncJson());
    expect(s.entries.single.id, 'e1');
  });

  test('device count: payload mein deviceId, merge par count badhta hai', () {
    final a = DairyStore()..ensureDeviceId();
    final b = DairyStore()..ensureDeviceId();
    expect(a.deviceId, isNot(b.deviceId));
    final payload = a.exportSyncJson();
    expect(payload['deviceId'], a.deviceId);
    expect(payload['installCount'], greaterThanOrEqualTo(1));
    b.mergeRemote(payload);
    expect(b.knownDeviceIds, containsAll([a.deviceId, b.deviceId]));
    expect(b.installCount, greaterThanOrEqualTo(2));
    a.mergeRemote(b.exportSyncJson());
    expect(a.installCount, greaterThanOrEqualTo(2));
  });

  test('naye EType values contract ke mutabiq', () {
    expect(EType.supplierPurchase, 'supplierPurchase');
    expect(EType.supplierPayment, 'supplierPayment');
    expect(EType.dayClose, 'dayClose');
    expect(EType.chillerTemp, 'chillerTemp');
    expect(EType.chillerClean, 'chillerClean');
  });
}
