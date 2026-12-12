import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Entry types (stored as strings).
class EType {
  static const farm = 'farm'; // bhainson se nikla doodh
  static const chillerIn = 'chillerIn';
  static const chillerOut =
      'chillerOut'; // dest: shop1/shop2/khata/dahi/wastage
  static const shopSale = 'shopSale'; // shop 1/2, rate, cash
  static const khataSale = 'khataSale'; // customer, rate, udhaar
  static const dahiMade = 'dahiMade'; // qty = dahi kg, milkUsed
  static const dahiSale = 'dahiSale'; // shop ya khata
  static const payment = 'payment'; // customer se cash wasool
  static const wastage = 'wastage'; // shop/chiller kharab
  static const expense = 'expense';
  static const wandaIn = 'wandaIn'; // wanda/feed purchase kg
  static const wandaOut = 'wandaOut'; // wanda usage kg
  static const staffAdvance = 'staffAdvance';
  static const staffSalary = 'staffSalary';
  static const attendance = 'attendance'; // dest present/half/absent
  // v1.0.7 naye types (purana JSON in ke baghair bhi load hota hai).
  static const supplierPurchase = 'supplierPurchase'; // refId = supplier id
  static const supplierPayment = 'supplierPayment'; // refId = supplier id
  static const dayClose =
      'dayClose'; // amount = asal cash, qty = expected cash, note = farq wajah
  static const chillerTemp = 'chillerTemp'; // qty = temperature C, session
  static const chillerClean = 'chillerClean';
}

/// Payment modes (DairyEntry.payMode); khaali = purani entry / cash default.
class PayMode {
  static const cash = 'cash';
  static const jazzCash = 'jazzcash';
  static const easyPaisa = 'easypaisa';
  static const bank = 'bank';
  static const all = ['', cash, jazzCash, easyPaisa, bank];
}

// Purane/kharab JSON ke liye tolerant parsers: ek field ki type ghalat ho
// to poora record/data na ude.
String _s(Object? v, [String fallback = '']) => v == null ? fallback : '$v';
String? _sn(Object? v) => v == null ? null : '$v';
double _d(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

int? _i(Object? v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

bool _b(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v.toLowerCase() == 'true' || v == '1';
  return fallback;
}

class DairyEntry {
  DairyEntry({
    required this.id,
    required this.date,
    required this.type,
    this.qty = 0,
    this.rate = 0,
    this.amount = 0,
    this.shop,
    this.customerId,
    this.dest,
    this.session,
    this.milkUsed = 0,
    this.note = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.payMode = '',
    this.refId,
  });

  final String id;
  final String date; // yyyy-MM-dd
  final String type;
  final double qty; // kg / litre
  final double rate; // Rs per kg
  final double amount; // for payment/expense; sales compute qty*rate if 0
  final int? shop; // 1 or 2
  final String? customerId;
  final String? dest;
  final String? session; // subah / dopahar / shaam
  final double milkUsed;
  final String note;
  final String createdAt; // ISO time, kharcha/entry time note
  final String updatedAt; // v1.0.7: edit time, sync merge mein naya jeet-ta hai
  final String payMode; // '' / cash / jazzcash / easypaisa / bank
  final String? refId; // mirror expense link ya supplier id

  double get total => amount != 0 ? amount : qty * rate;

  /// Sync merge ke liye timestamp: updatedAt, warna createdAt (purani entry).
  String get syncTimestamp => updatedAt.isNotEmpty ? updatedAt : createdAt;

  DairyEntry copyWith({
    String? date,
    String? type,
    double? qty,
    double? rate,
    double? amount,
    int? shop,
    bool clearShop = false,
    String? customerId,
    bool clearCustomerId = false,
    String? dest,
    bool clearDest = false,
    String? session,
    bool clearSession = false,
    double? milkUsed,
    String? note,
    String? createdAt,
    String? updatedAt,
    String? payMode,
    String? refId,
    bool clearRefId = false,
  }) => DairyEntry(
    id: id,
    date: date ?? this.date,
    type: type ?? this.type,
    qty: qty ?? this.qty,
    rate: rate ?? this.rate,
    amount: amount ?? this.amount,
    shop: clearShop ? null : (shop ?? this.shop),
    customerId: clearCustomerId ? null : (customerId ?? this.customerId),
    dest: clearDest ? null : (dest ?? this.dest),
    session: clearSession ? null : (session ?? this.session),
    milkUsed: milkUsed ?? this.milkUsed,
    note: note ?? this.note,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    payMode: payMode ?? this.payMode,
    refId: clearRefId ? null : (refId ?? this.refId),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'type': type,
    'qty': qty,
    'rate': rate,
    'amount': amount,
    'shop': shop,
    'customerId': customerId,
    'dest': dest,
    'session': session,
    'milkUsed': milkUsed,
    'note': note,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'payMode': payMode,
    'refId': refId,
  };

  factory DairyEntry.fromJson(Map<String, dynamic> j) => DairyEntry(
    id: _s(j['id']),
    date: _s(j['date']),
    type: _s(j['type']),
    qty: _d(j['qty']),
    rate: _d(j['rate']),
    amount: _d(j['amount']),
    shop: _i(j['shop']),
    customerId: _sn(j['customerId']),
    dest: _sn(j['dest']),
    session: _sn(j['session']),
    milkUsed: _d(j['milkUsed']),
    note: _s(j['note']),
    createdAt: _s(j['createdAt']),
    updatedAt: _s(j['updatedAt']),
    payMode: _s(j['payMode']),
    refId: _sn(j['refId']),
  );
}

class Customer {
  Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.rate = 180,
    this.openingBalance = 0,
    this.dailyQty = 0,
    this.paused = false,
    this.updatedAt = '',
    this.archived = false,
  });
  final String id;
  final String name;
  final String phone;
  final double rate;
  final double openingBalance;
  final double dailyQty; // rozana fixed quantity
  final bool paused; // chhutti / pause
  final String updatedAt; // sync: naya edit jeet-ta hai
  final bool
  archived; // v1.0.7: purana customer, list se chhupa, hisaab mehfooz

  Customer copyWith({
    String? name,
    String? phone,
    double? rate,
    double? openingBalance,
    double? dailyQty,
    bool? paused,
    String? updatedAt,
    bool? archived,
  }) => Customer(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    rate: rate ?? this.rate,
    openingBalance: openingBalance ?? this.openingBalance,
    dailyQty: dailyQty ?? this.dailyQty,
    paused: paused ?? this.paused,
    updatedAt: updatedAt ?? this.updatedAt,
    archived: archived ?? this.archived,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'rate': rate,
    'openingBalance': openingBalance,
    'dailyQty': dailyQty,
    'paused': paused,
    'updatedAt': updatedAt,
    'archived': archived,
  };
  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: _s(j['id']),
    name: _s(j['name']),
    phone: _s(j['phone']),
    rate: _d(j['rate'], 180),
    openingBalance: _d(j['openingBalance']),
    dailyQty: _d(j['dailyQty']),
    paused: _b(j['paused']),
    updatedAt: _s(j['updatedAt']),
    archived: _b(j['archived']),
  );
}

/// v1.0.7 supplier (wanda/feed waghera): purchase/payment entries
/// refId = supplier id se judti hain.
class Supplier {
  Supplier({
    required this.id,
    required this.name,
    this.phone = '',
    this.kind = 'wanda',
    this.openingBalance = 0,
    this.archived = false,
    this.updatedAt = '',
  });
  final String id;
  final String name;
  final String phone;
  final String kind; // wanda / feed / other
  final double openingBalance; // supplier ko dena hai (+) se shuru
  final bool archived;
  final String updatedAt;

  Supplier copyWith({
    String? name,
    String? phone,
    String? kind,
    double? openingBalance,
    bool? archived,
    String? updatedAt,
  }) => Supplier(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    kind: kind ?? this.kind,
    openingBalance: openingBalance ?? this.openingBalance,
    archived: archived ?? this.archived,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'kind': kind,
    'openingBalance': openingBalance,
    'archived': archived,
    'updatedAt': updatedAt,
  };
  factory Supplier.fromJson(Map<String, dynamic> j) => Supplier(
    id: _s(j['id']),
    name: _s(j['name']),
    phone: _s(j['phone']),
    kind: _s(j['kind'], 'wanda').isEmpty ? 'wanda' : _s(j['kind']),
    openingBalance: _d(j['openingBalance']),
    archived: _b(j['archived']),
    updatedAt: _s(j['updatedAt']),
  );
}

class Staff {
  Staff({
    required this.id,
    required this.name,
    this.phone = '',
    this.monthlySalary = 0,
    this.updatedAt = '',
  });
  final String id;
  final String name;
  final String phone;
  final double monthlySalary;
  final String updatedAt;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'monthlySalary': monthlySalary,
    'updatedAt': updatedAt,
  };
  Staff copyWith({
    String? name,
    String? phone,
    double? monthlySalary,
    String? updatedAt,
  }) => Staff(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    monthlySalary: monthlySalary ?? this.monthlySalary,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  factory Staff.fromJson(Map<String, dynamic> j) => Staff(
    id: _s(j['id']),
    name: _s(j['name']),
    phone: _s(j['phone']),
    monthlySalary: _d(j['monthlySalary']),
    updatedAt: _s(j['updatedAt']),
  );
}

/// Entry validation warning (English first, Urdu second).
/// code: negative/zero/tooMuch/futureDate/invalidDate/duplicate/
/// chillerOutOverBalance/wandaOutOverStock/shopSaleOverRemaining/
/// dahiSaleOverRemaining/invalidPayMode/missingRef
class EntryWarning {
  const EntryWarning(this.code, this.messageEn, this.messageUr);
  final String code;
  final String messageEn;
  final String messageUr;
  String get message => '$messageEn / $messageUr';
  @override
  String toString() => message;
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class DairyStore extends ChangeNotifier {
  static const dataKey = 'mughal_dairy_v1';
  static const backupKey = 'mughal_dairy_v1_backup';
  static const corruptBackupKey = 'mughal_dairy_v1_backup_corrupt';

  List<DairyEntry> entries = [];
  List<Customer> customers = [];
  List<Staff> staff = [];
  List<Supplier> suppliers = [];
  double wandaLowKg = 100;
  String whatsappNumber =
      '923090808180'; // pehla rabta number, settings se changeable
  String reportWhatsappNumber =
      '923085270907'; // rozana daily report isi number par jati hai
  double defaultRate = 180;
  String? lastChillerClearDate;
  double micX = -1;
  double micY = -1;
  List<String> rateHistory = [];
  bool loaded = false;

  /// Multi-mobile sync: delete shuda ids (tombstones) taake doosre
  /// mobile se purani copy wapas na aa jaye. id -> delete time ISO.
  Map<String, String> deletedIds = {};
  String settingsUpdatedAt = '';
  String syncStatus = 'Sync ON / سنک آن ہے';
  String lastSyncAt = '';

  /// Load par data kharab mila tha (raw corruptBackupKey mein mehfooz hai,
  /// main key wipe nahi hui). UI/coordinator warning dikha sakta hai.
  bool loadCorrupted = false;
  int skippedRecordsOnLoad = 0;

  /// Anonymous install/device count: har install ka apna random deviceId
  /// (koi personal data nahi), sync payload mein jata hai. Server endpoint
  /// coordinator baad mein lagayega; tab tak knownDeviceIds union se
  /// installCount local andaza hai.
  String deviceId = '';
  List<String> knownDeviceIds = [];
  int installCount = 0;

  String ensureDeviceId() {
    if (deviceId.isEmpty) {
      final r = Random.secure();
      final hex = List.generate(
        16,
        (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      deviceId = 'dev-$hex';
    }
    if (!knownDeviceIds.contains(deviceId)) knownDeviceIds.add(deviceId);
    if (installCount < knownDeviceIds.length) {
      installCount = knownDeviceIds.length;
    }
    return deviceId;
  }

  /// Local tabdeeli par cloud sync ko khabar (sync.dart lagata hai).
  void Function()? onLocalChange;
  bool _applyingRemote = false;

  List<T> _parseList<T>(
    Object? raw,
    T Function(Map<String, dynamic>) fromJson,
    String Function(T) idOf,
  ) {
    final out = <T>[];
    if (raw is! List) return out;
    for (final e in raw) {
      try {
        if (e is! Map) {
          skippedRecordsOnLoad++;
          continue;
        }
        final v = fromJson(Map<String, dynamic>.from(e));
        if (idOf(v).isEmpty) {
          skippedRecordsOnLoad++;
          continue;
        }
        out.add(v);
      } catch (_) {
        skippedRecordsOnLoad++;
      }
    }
    return out;
  }

  /// Ek JSON map ko state mein lagao. Kharab type par throw karega taake
  /// load() backup copy par ja sake; aadhi state nahi lagti.
  void _applyStateJson(Map<String, dynamic> j) {
    final newEntries = _parseList(
      j['entries'],
      DairyEntry.fromJson,
      (e) => e.id,
    );
    final newCustomers = _parseList(
      j['customers'],
      Customer.fromJson,
      (c) => c.id,
    );
    final newStaff = _parseList(j['staff'], Staff.fromJson, (m) => m.id);
    final newSuppliers = _parseList(
      j['suppliers'],
      Supplier.fromJson,
      (m) => m.id,
    );
    entries = newEntries;
    customers = newCustomers;
    staff = newStaff;
    suppliers = newSuppliers;
    wandaLowKg = _d(j['wandaLowKg'], 100);
    final wa = _sn(j['whatsappNumber']);
    if (wa != null && wa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
      whatsappNumber = wa;
    }
    final reportWa = _sn(j['reportWhatsappNumber']);
    if (reportWa != null &&
        reportWa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
      reportWhatsappNumber = reportWa;
    }
    final rate = _d(j['defaultRate'], 180);
    if (rate > 0) defaultRate = rate;
    lastChillerClearDate = _sn(j['lastChillerClearDate']);
    micX = _d(j['micX'], -1);
    micY = _d(j['micY'], -1);
    rateHistory = (j['rateHistory'] as List? ?? []).map((e) => '$e').toList();
    deletedIds = ((j['deletedIds'] as Map?) ?? {}).map(
      (k, v) => MapEntry('$k', '$v'),
    );
    settingsUpdatedAt = _s(j['settingsUpdatedAt']);
    lastSyncAt = _s(j['lastSyncAt']);
    deviceId = _s(j['deviceId']);
    knownDeviceIds = (j['knownDeviceIds'] as List? ?? [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    installCount = _i(j['installCount']) ?? 0;
    ensureDeviceId();
  }

  bool _tryApplyRaw(String? raw) {
    if (raw == null || raw.isEmpty) return false;
    try {
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic>) return false;
      // entries/customers maujood hon to list hi hon, warna kharab data.
      for (final k in ['entries', 'customers', 'staff', 'suppliers']) {
        if (j.containsKey(k) && j[k] != null && j[k] is! List) return false;
      }
      _applyStateJson(j);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> load() async {
    loadCorrupted = false;
    skippedRecordsOnLoad = 0;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(dataKey);
      if (raw != null) {
        if (_tryApplyRaw(raw)) {
          // Migration copy: purani achi copy backup key mein mehfooz,
          // taake naye version ki pehli save se pehle bhi wapas ja sakain.
          // Kuch records skip hue hon to raw corrupt copy mein bhi rakho.
          await p.setString(backupKey, raw);
          if (skippedRecordsOnLoad > 0) {
            loadCorrupted = true;
            await p.setString(corruptBackupKey, raw);
          }
        } else {
          // Kharab data: raw ko corrupt backup mein copy karo, main key
          // WIPE NAHI karo, phir pichli achi backup copy se recover karo.
          loadCorrupted = true;
          await p.setString(corruptBackupKey, raw);
          final backup = p.getString(backupKey);
          if (!_tryApplyRaw(backup)) {
            entries = [];
            customers = [];
            staff = [];
            suppliers = [];
            ensureDeviceId();
          }
        }
      } else {
        ensureDeviceId();
      }
    } catch (_) {
      // SharedPreferences hi fail ho to khaali state, app band na ho.
      ensureDeviceId();
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _saveChain = Future.value();

  void _save() {
    notifyListeners(); // UI foran update ho, disk write baad mein
    final snapshot = jsonEncode({
      'entries': entries.map((e) => e.toJson()).toList(),
      'customers': customers.map((c) => c.toJson()).toList(),
      'staff': staff.map((c) => c.toJson()).toList(),
      'suppliers': suppliers.map((c) => c.toJson()).toList(),
      'wandaLowKg': wandaLowKg,
      'whatsappNumber': whatsappNumber,
      'reportWhatsappNumber': reportWhatsappNumber,
      'defaultRate': defaultRate,
      'lastChillerClearDate': lastChillerClearDate,
      'micX': micX,
      'micY': micY,
      'rateHistory': rateHistory,
      'deletedIds': deletedIds,
      'settingsUpdatedAt': settingsUpdatedAt,
      'lastSyncAt': lastSyncAt,
      'deviceId': deviceId,
      'knownDeviceIds': knownDeviceIds,
      'installCount': installCount,
    });
    // Writes queue mein: tez entries par purana snapshot naye ko na kaate.
    _saveChain = _saveChain
        .then((_) async {
          final p = await SharedPreferences.getInstance();
          // Har save par pichli ACHHI copy backup key mein. Pichli copy
          // kharab ho to backup ko us se overwrite NAHI karna.
          final prev = p.getString(dataKey);
          if (prev != null && prev != snapshot) {
            try {
              if (jsonDecode(prev) is Map<String, dynamic>) {
                await p.setString(backupKey, prev);
              }
            } catch (_) {}
          }
          await p.setString(dataKey, snapshot);
        })
        .catchError((_) {});
    if (!_applyingRemote) onLocalChange?.call();
  }

  /// Direct field change ke baad coordinator ke liye public save.
  void saveNow() => _save();

  /// Disk writes mukammal hone ka intezar (test / app band hone se pehle).
  Future<void> flushSaves() => _saveChain;

  /// Ab ka timestamp, [after] se lazmi aage (tez edit/delete/restore
  /// ek hi millisecond mein hon to bhi sync order sahi rahe).
  String _nextTimestamp([String after = '']) {
    var now = DateTime.now();
    final prev = DateTime.tryParse(after);
    if (prev != null && !now.isAfter(prev)) {
      now = prev.add(const Duration(milliseconds: 1));
    }
    return now.toIso8601String();
  }

  void _touchSettings() =>
      settingsUpdatedAt = _nextTimestamp(settingsUpdatedAt);

  /// Settings timestamp bump + save (har settings change par lazmi).
  void touchSettings() {
    _touchSettings();
    _save();
  }

  DairyEntry _stampedNew(DairyEntry e) {
    final now = DateTime.now().toIso8601String();
    final created = e.createdAt.isEmpty ? now : e.createdAt;
    final updated = e.updatedAt.isEmpty ? created : e.updatedAt;
    if (created == e.createdAt && updated == e.updatedAt) return e;
    return e.copyWith(createdAt: created, updatedAt: updated);
  }

  DairyEntry? entryById(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Nayi entry. Attendance double-count rok: same staff + date + session
  /// pehle se ho to nayi entry nahi banti, purani update ho jati hai.
  /// Same id dobara aaye to bhi update (duplicate nahi).
  bool addEntry(DairyEntry e) {
    final stamped = _stampedNew(e);
    if (stamped.type == EType.attendance) {
      final dup = _attendanceDuplicate(stamped);
      if (dup != null && dup.id != stamped.id) {
        return updateEntry(
          dup.copyWith(
            qty: stamped.qty,
            dest: stamped.dest,
            clearDest: stamped.dest == null,
            note: stamped.note,
            payMode: stamped.payMode,
          ),
        );
      }
    }
    final i = entries.indexWhere((x) => x.id == stamped.id);
    if (i >= 0) return updateEntry(stamped);
    entries.add(stamped);
    deletedIds.remove(stamped.id);
    _save();
    return true;
  }

  DairyEntry? _attendanceDuplicate(DairyEntry e) {
    for (final x in entries) {
      if (x.id != e.id &&
          x.type == EType.attendance &&
          x.customerId == e.customerId &&
          x.date == e.date &&
          (x.session ?? '') == (e.session ?? '')) {
        return x;
      }
    }
    return null;
  }

  /// Mirror entries: refId se judi expense, ya purani wanda wali
  /// `id-expense` suffix wali. Dono taraf se link chalti hai.
  List<DairyEntry> _mirrorsOf(DairyEntry e) => entries
      .where(
        (x) =>
            x.id != e.id &&
            (x.refId == e.id ||
                (e.refId != null && x.id == e.refId) ||
                x.id == '${e.id}-expense' ||
                e.id == '${x.id}-expense'),
      )
      .toList();

  /// Entry edit: updatedAt = now, mirror expense saath update,
  /// notify + save + onLocalChange (_save se). Attendance edit se
  /// duplicate bane to doosri attendance hat jati hai (double-count nahi).
  bool updateEntry(DairyEntry e) {
    final i = entries.indexWhere((x) => x.id == e.id);
    if (i < 0) return false;
    final old = entries[i];
    final stamp = _nextTimestamp(
      old.syncTimestamp.compareTo(e.syncTimestamp) > 0
          ? old.syncTimestamp
          : e.syncTimestamp,
    );
    final updated = e.copyWith(
      createdAt: e.createdAt.isEmpty ? old.createdAt : e.createdAt,
      updatedAt: stamp,
    );
    entries[i] = updated;
    deletedIds.remove(updated.id);
    // Mirror saath: date/qty/rate/amount/shop/session/payMode same.
    for (final m in _mirrorsOf(updated)) {
      final mi = entries.indexWhere((x) => x.id == m.id);
      if (mi < 0) continue;
      var note = m.note;
      if (updated.type == EType.wandaIn &&
          m.type == EType.expense &&
          m.note.startsWith('Wanda purchase')) {
        String num(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
        note =
            'Wanda purchase ${num(updated.qty)} kg @ '
            'Rs ${num(updated.rate)}/kg'
            '${updated.note.isEmpty ? '' : ' - ${updated.note}'}';
      }
      entries[mi] = m.copyWith(
        date: updated.date,
        qty: updated.qty,
        rate: updated.rate,
        amount: updated.amount,
        shop: updated.shop,
        clearShop: updated.shop == null,
        session: updated.session,
        clearSession: updated.session == null,
        payMode: updated.payMode,
        note: note,
        updatedAt: _nextTimestamp(m.syncTimestamp),
      );
      deletedIds.remove(m.id);
    }
    if (updated.type == EType.attendance) {
      final dup = _attendanceDuplicate(updated);
      if (dup != null) {
        entries.removeWhere((x) => x.id == dup.id);
        deletedIds[dup.id] = _nextTimestamp(dup.syncTimestamp);
      }
    }
    _save();
    return true;
  }

  /// Delete (confirm dialog UI mein). Return deleted entry, undo ke liye
  /// restoreEntry(entry) ko do. Na mile to null.
  DairyEntry? deleteEntry(String id) {
    final i = entries.indexWhere((e) => e.id == id);
    if (i < 0) return null;
    final removed = entries.removeAt(i);
    deletedIds[id] = _nextTimestamp(removed.syncTimestamp);
    _save();
    return removed;
  }

  /// Entry + us ki mirror expense ikathay delete, undo list return.
  List<DairyEntry> deleteEntryWithMirror(String id) {
    final e = entryById(id);
    if (e == null) return [];
    final all = [e, ..._mirrorsOf(e)];
    for (final x in all) {
      entries.removeWhere((y) => y.id == x.id);
      deletedIds[x.id] = _nextTimestamp(x.syncTimestamp);
    }
    _save();
    return all;
  }

  /// Undo delete: tombstone hata kar entry wapas, updatedAt = now taake
  /// sync par doosre mobile ka purana tombstone ise phir na uraye.
  bool restoreEntry(DairyEntry e) {
    final restored = e.copyWith(
      updatedAt: _nextTimestamp(
        (deletedIds[e.id] ?? '').compareTo(e.syncTimestamp) > 0
            ? deletedIds[e.id]!
            : e.syncTimestamp,
      ),
    );
    deletedIds.remove(e.id);
    final i = entries.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      entries[i] = restored;
    } else {
      entries.add(restored);
    }
    _save();
    return true;
  }

  void restoreEntries(Iterable<DairyEntry> list) {
    for (final e in list) {
      final restored = e.copyWith(
        updatedAt: _nextTimestamp(
          (deletedIds[e.id] ?? '').compareTo(e.syncTimestamp) > 0
              ? deletedIds[e.id]!
              : e.syncTimestamp,
        ),
      );
      deletedIds.remove(e.id);
      final i = entries.indexWhere((x) => x.id == e.id);
      if (i >= 0) {
        entries[i] = restored;
      } else {
        entries.add(restored);
      }
    }
    _save();
  }

  // ---- Customer helpers (edit / archive / duplicate) ----
  static String normalizeName(String n) =>
      n.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Phone ke aakhri 10 digits: 0309... aur 92309... ek hi number.
  static String normalizePhone(String p) {
    final d = p.replaceAll(RegExp(r'[^0-9]'), '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  /// Duplicate customers: same phone (aakhri 10 digits) ya same naam.
  List<Customer> duplicateCustomers({
    required String name,
    String phone = '',
    String? excludeId,
  }) {
    final n = normalizeName(name);
    final ph = normalizePhone(phone);
    return customers.where((c) {
      if (c.id == excludeId) return false;
      final samePhone = ph.length >= 7 && normalizePhone(c.phone) == ph;
      final sameName = n.isNotEmpty && normalizeName(c.name) == n;
      return samePhone || sameName;
    }).toList();
  }

  Customer? findDuplicateCustomer({
    required String name,
    String phone = '',
    String? excludeId,
  }) {
    final d = duplicateCustomers(
      name: name,
      phone: phone,
      excludeId: excludeId,
    );
    return d.isEmpty ? null : d.first;
  }

  bool isDuplicateCustomer({
    required String name,
    String phone = '',
    String? excludeId,
  }) =>
      findDuplicateCustomer(name: name, phone: phone, excludeId: excludeId) !=
      null;

  List<Customer> get activeCustomers =>
      customers.where((c) => !c.archived).toList();
  List<Customer> get archivedCustomers =>
      customers.where((c) => c.archived).toList();

  bool addCustomer(Customer c) {
    final stamped = c.updatedAt.isEmpty
        ? c.copyWith(updatedAt: DateTime.now().toIso8601String())
        : c;
    final i = customers.indexWhere((x) => x.id == stamped.id);
    if (i >= 0) {
      customers[i] = stamped;
    } else {
      customers.add(stamped);
    }
    deletedIds.remove(stamped.id);
    _save();
    return true;
  }

  /// Customer archive/unarchive: hisaab mehfooz, list se chhupa.
  bool archiveCustomer(String id, {bool archived = true}) {
    final c = customerById(id);
    if (c == null) return false;
    updateCustomer(c.copyWith(archived: archived));
    return true;
  }

  bool unarchiveCustomer(String id) => archiveCustomer(id, archived: false);

  Customer? deleteCustomer(String id) {
    final i = customers.indexWhere((c) => c.id == id);
    if (i < 0) return null;
    final removed = customers.removeAt(i);
    deletedIds[id] = _nextTimestamp(removed.updatedAt);
    _save();
    return removed;
  }

  /// Undo customer delete (tombstone hata kar, naya timestamp).
  bool restoreCustomer(Customer c) {
    final restored = c.copyWith(
      updatedAt: _nextTimestamp(
        (deletedIds[c.id] ?? '').compareTo(c.updatedAt) > 0
            ? deletedIds[c.id]!
            : c.updatedAt,
      ),
    );
    deletedIds.remove(c.id);
    final i = customers.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      customers[i] = restored;
    } else {
      customers.add(restored);
    }
    _save();
    return true;
  }

  // ---- Supplier helpers ----
  Supplier? supplierById(String? id) {
    for (final m in suppliers) {
      if (m.id == id) return m;
    }
    return null;
  }

  List<Supplier> get activeSuppliers =>
      suppliers.where((m) => !m.archived).toList();
  List<Supplier> get archivedSuppliers =>
      suppliers.where((m) => m.archived).toList();

  List<Supplier> duplicateSuppliers({
    required String name,
    String phone = '',
    String? excludeId,
  }) {
    final n = normalizeName(name);
    final ph = normalizePhone(phone);
    return suppliers.where((m) {
      if (m.id == excludeId) return false;
      return (ph.length >= 7 && normalizePhone(m.phone) == ph) ||
          (n.isNotEmpty && normalizeName(m.name) == n);
    }).toList();
  }

  bool addSupplier(Supplier m) {
    final stamped = m.updatedAt.isEmpty
        ? m.copyWith(updatedAt: DateTime.now().toIso8601String())
        : m;
    final i = suppliers.indexWhere((x) => x.id == stamped.id);
    if (i >= 0) {
      suppliers[i] = stamped;
    } else {
      suppliers.add(stamped);
    }
    deletedIds.remove(stamped.id);
    _save();
    return true;
  }

  bool updateSupplier(Supplier m) {
    final i = suppliers.indexWhere((x) => x.id == m.id);
    if (i < 0) return false;
    suppliers[i] = m.copyWith(
      updatedAt: _nextTimestamp(
        suppliers[i].updatedAt.compareTo(m.updatedAt) > 0
            ? suppliers[i].updatedAt
            : m.updatedAt,
      ),
    );
    deletedIds.remove(m.id);
    _save();
    return true;
  }

  bool editSupplier(Supplier m) => updateSupplier(m);

  bool archiveSupplier(String id, {bool archived = true}) {
    final m = supplierById(id);
    if (m == null) return false;
    return updateSupplier(m.copyWith(archived: archived));
  }

  Supplier? deleteSupplier(String id) {
    final i = suppliers.indexWhere((m) => m.id == id);
    if (i < 0) return null;
    final removed = suppliers.removeAt(i);
    deletedIds[id] = _nextTimestamp(removed.updatedAt);
    _save();
    return removed;
  }

  bool restoreSupplier(Supplier m) {
    final restored = m.copyWith(
      updatedAt: _nextTimestamp(
        (deletedIds[m.id] ?? '').compareTo(m.updatedAt) > 0
            ? deletedIds[m.id]!
            : m.updatedAt,
      ),
    );
    deletedIds.remove(m.id);
    final i = suppliers.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      suppliers[i] = restored;
    } else {
      suppliers.add(restored);
    }
    _save();
    return true;
  }

  /// Supplier ko dena baqaya: opening + purchases - payments (date tak).
  double supplierBalance(String supplierId, String upToDate) {
    var bal = supplierById(supplierId)?.openingBalance ?? 0;
    for (final e in upTo(
      upToDate,
    ).where((e) => e.refId == supplierId || e.customerId == supplierId)) {
      if (e.type == EType.supplierPurchase) bal += e.total;
      if (e.type == EType.supplierPayment) bal -= e.total;
    }
    return bal;
  }

  double supplierPurchaseTotal(String supplierId, String upToDate) => _sum(
    upTo(upToDate).where(
      (e) =>
          (e.refId == supplierId || e.customerId == supplierId) &&
          e.type == EType.supplierPurchase,
    ),
    (e) => e.total,
  );
  double supplierPaymentTotal(String supplierId, String upToDate) => _sum(
    upTo(upToDate).where(
      (e) =>
          (e.refId == supplierId || e.customerId == supplierId) &&
          e.type == EType.supplierPayment,
    ),
    (e) => e.total,
  );

  // ---- Settings (har change par timestamp lazmi) ----
  void setWhatsapp(String n) {
    if (n.replaceAll(RegExp(r'[^0-9]'), '').length < 10) return;
    whatsappNumber = n;
    _touchSettings();
    _save();
  }

  void setReportWhatsapp(String n) {
    if (n.replaceAll(RegExp(r'[^0-9]'), '').length < 10) return;
    reportWhatsappNumber = n;
    _touchSettings();
    _save();
  }

  void setLastChillerClearDate(String? date) {
    lastChillerClearDate = date;
    _touchSettings();
    _save();
  }

  void setDefaultRate(double r) {
    if (r > 0) {
      defaultRate = r;
      _touchSettings();
      _save();
    }
  }

  Customer? customerById(String? id) {
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<DairyEntry> onDate(String date) =>
      entries.where((e) => e.date == date).toList();
  List<DairyEntry> upTo(String date) =>
      entries.where((e) => e.date.compareTo(date) <= 0).toList();

  double _sum(Iterable<DairyEntry> es, double Function(DairyEntry) f) =>
      es.fold(0.0, (a, e) => a + f(e));

  // ---- Daily figures ----
  double farmTotal(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.farm), (e) => e.qty);
  double chillerIn(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.chillerIn), (e) => e.qty);
  double chillerOut(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.chillerOut), (e) => e.qty);
  double chillerInSession(String d, String session) => _sum(
    onDate(d).where((e) => e.type == EType.chillerIn && e.session == session),
    (e) => e.qty,
  );
  double chillerOutSession(String d, String session) => _sum(
    onDate(d).where((e) => e.type == EType.chillerOut && e.session == session),
    (e) => e.qty,
  );
  double chillerBalance(String d) =>
      _sum(upTo(d).where((e) => e.type == EType.chillerIn), (e) => e.qty) -
      _sum(upTo(d).where((e) => e.type == EType.chillerOut), (e) => e.qty);

  double shopReceived(String d, int shop) => _sum(
    onDate(d).where((e) => e.type == EType.chillerOut && e.dest == 'shop$shop'),
    (e) => e.qty,
  );
  double shopSoldQty(String d, int shop) => _sum(
    onDate(d).where((e) => e.type == EType.shopSale && e.shop == shop),
    (e) => e.qty,
  );
  double shopSaleAmount(String d, int shop) => _sum(
    onDate(d).where(
      (e) =>
          (e.type == EType.shopSale || e.type == EType.dahiSale) &&
          e.shop == shop,
    ),
    (e) => e.total,
  );
  double shopRemaining(String d, int shop) {
    final received = _sum(
      upTo(d).where((e) => e.type == EType.chillerOut && e.dest == 'shop$shop'),
      (e) => e.qty,
    );
    final sold = _sum(
      upTo(d).where((e) => e.type == EType.shopSale && e.shop == shop),
      (e) => e.qty,
    );
    final waste = _sum(
      upTo(d).where((e) => e.type == EType.wastage && e.shop == shop),
      (e) => e.qty,
    );
    return received - sold - waste;
  }

  double dahiMade(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.dahiMade), (e) => e.qty);
  double dahiMilkUsed(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.dahiMade), (e) => e.milkUsed);
  double dahiSoldQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.dahiSale), (e) => e.qty);
  double dahiRemaining(String d) =>
      _sum(upTo(d).where((e) => e.type == EType.dahiMade), (e) => e.qty) -
      _sum(upTo(d).where((e) => e.type == EType.dahiSale), (e) => e.qty);

  /// Rate-wise sale breakdown: rate -> [qty, amount]
  Map<double, List<double>> rateBreakdown(String d) {
    final m = <double, List<double>>{};
    for (final e in onDate(d).where(
      (e) =>
          e.type == EType.shopSale ||
          e.type == EType.khataSale ||
          e.type == EType.dahiSale,
    )) {
      final v = m.putIfAbsent(e.rate, () => [0, 0]);
      v[0] += e.qty;
      v[1] += e.total;
    }
    return m;
  }

  double khataSaleAmount(String d) => _sum(
    onDate(d).where(
      (e) =>
          e.type == EType.khataSale ||
          (e.type == EType.dahiSale && e.customerId != null),
    ),
    (e) => e.total,
  );
  double khataSaleQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.khataSale), (e) => e.qty);
  double paymentsReceived(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.payment), (e) => e.total);
  double cashSaleAmount(String d) => _sum(
    onDate(d).where(
      (e) =>
          e.type == EType.shopSale ||
          (e.type == EType.dahiSale && e.shop != null),
    ),
    (e) => e.total,
  );
  double totalCashReceived(String d) => cashSaleAmount(d) + paymentsReceived(d);
  double expenses(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.expense), (e) => e.total);
  double wastageQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.wastage), (e) => e.qty);

  /// Saara record Google Drive par save karne ke liye backup JSON.
  /// deviceId backup mein NAHI jata (har install ki apni pehchan).
  String exportBackupJson() => const JsonEncoder.withIndent('  ').convert({
    'app': 'Mughal Dairy Milk',
    'backupVersion': 2,
    'exportedAt': DateTime.now().toIso8601String(),
    'entries': entries.map((e) => e.toJson()).toList(),
    'customers': customers.map((c) => c.toJson()).toList(),
    'staff': staff.map((c) => c.toJson()).toList(),
    'suppliers': suppliers.map((c) => c.toJson()).toList(),
    'deletedIds': deletedIds,
    'wandaLowKg': wandaLowKg,
    'whatsappNumber': whatsappNumber,
    'reportWhatsappNumber': reportWhatsappNumber,
    'defaultRate': defaultRate,
    'lastChillerClearDate': lastChillerClearDate,
    'rateHistory': rateHistory,
    'settingsUpdatedAt': settingsUpdatedAt,
    'installCount': installCount,
  });

  /// Drive se chuni backup file restore kare; ghalat file par data na badle.
  /// Restore tombstone fix: restore shuda ids ke tombstone hat-te hain aur
  /// har record par naya updatedAt lagta hai, taake sync par doosre mobile
  /// ka purana tombstone / purani copy restore ko wapas na uraye.
  bool importBackupJson(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic> || j['entries'] is! List) return false;
      final stamp = _nextTimestamp(settingsUpdatedAt);
      List<T> parse<T>(
        String key,
        T Function(Map<String, dynamic>) f,
        String Function(T) idOf,
      ) {
        final out = <T>[];
        for (final e in (j[key] as List? ?? [])) {
          if (e is! Map) continue;
          final v = f(Map<String, dynamic>.from(e));
          if (idOf(v).isNotEmpty) out.add(v);
        }
        return out;
      }

      final newEntries = parse(
        'entries',
        DairyEntry.fromJson,
        (e) => e.id,
      ).map((e) => e.copyWith(updatedAt: stamp)).toList();
      final newCustomers = parse(
        'customers',
        Customer.fromJson,
        (c) => c.id,
      ).map((c) => c.copyWith(updatedAt: stamp)).toList();
      final newStaff = parse(
        'staff',
        Staff.fromJson,
        (m) => m.id,
      ).map((m) => m.copyWith(updatedAt: stamp)).toList();
      final newSuppliers = parse(
        'suppliers',
        Supplier.fromJson,
        (m) => m.id,
      ).map((m) => m.copyWith(updatedAt: stamp)).toList();
      entries = newEntries;
      customers = newCustomers;
      staff = newStaff;
      suppliers = newSuppliers;
      // Backup ke tombstone rakho, magar jo record restore hua us ka nahi.
      final present = <String>{
        ...newEntries.map((e) => e.id),
        ...newCustomers.map((c) => c.id),
        ...newStaff.map((m) => m.id),
        ...newSuppliers.map((m) => m.id),
      };
      deletedIds = ((j['deletedIds'] as Map?) ?? {}).map(
        (k, v) => MapEntry('$k', '$v'),
      )..removeWhere((id, _) => present.contains(id));
      wandaLowKg = _d(j['wandaLowKg'], wandaLowKg);
      final wa = _sn(j['whatsappNumber']);
      if (wa != null && wa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
        whatsappNumber = wa;
      }
      final reportWa = _sn(j['reportWhatsappNumber']);
      if (reportWa != null &&
          reportWa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
        reportWhatsappNumber = reportWa;
      }
      final rate = _d(j['defaultRate']);
      if (rate > 0) defaultRate = rate;
      lastChillerClearDate =
          _sn(j['lastChillerClearDate']) ?? lastChillerClearDate;
      rateHistory = (j['rateHistory'] as List? ?? []).map((e) => '$e').toList();
      final ic = _i(j['installCount']) ?? 0;
      if (ic > installCount) installCount = ic;
      ensureDeviceId();
      _touchSettings();
      _save();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---- Validation warnings ----
  /// Entry save karne se pehle check: duplicate / zyada / negative /
  /// future date / chiller-out balance se zyada waghera.
  /// Warnings ki list return hoti hai (khaali = sab theek), entry
  /// block nahi hoti — UI confirm dikha sakta hai.
  List<EntryWarning> validateEntry(DairyEntry e, {DateTime? today}) {
    final w = <EntryWarning>[];
    String num(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
    if (e.qty < 0 || e.rate < 0 || e.amount < 0 || e.milkUsed < 0) {
      w.add(
        const EntryWarning(
          'negative',
          'Negative quantity/amount is not allowed',
          'منفی مقدار یا رقم درست نہیں',
        ),
      );
    }
    const qtyTypes = {
      EType.farm,
      EType.chillerIn,
      EType.chillerOut,
      EType.shopSale,
      EType.khataSale,
      EType.dahiMade,
      EType.dahiSale,
      EType.wastage,
      EType.wandaIn,
      EType.wandaOut,
    };
    if (qtyTypes.contains(e.type) && e.qty == 0) {
      w.add(const EntryWarning('zero', 'Quantity is zero', 'مقدار صفر ہے'));
    }
    if ((e.type == EType.payment ||
            e.type == EType.expense ||
            e.type == EType.supplierPayment) &&
        e.total == 0) {
      w.add(const EntryWarning('zero', 'Amount is zero', 'رقم صفر ہے'));
    }
    // Zyada (ghair-mamooli bari) values: ghalti se extra zero lag gaya ho.
    final qtyLimit = e.type == EType.wandaIn || e.type == EType.wandaOut
        ? 20000.0
        : 5000.0;
    if (e.type != EType.chillerTemp && e.qty > qtyLimit) {
      w.add(
        EntryWarning(
          'tooMuch',
          'Quantity ${num(e.qty)} kg looks too large',
          'مقدار ${num(e.qty)} کلو بہت زیادہ لگ رہی ہے',
        ),
      );
    }
    if (e.amount > 10000000 || e.total > 10000000) {
      w.add(
        EntryWarning(
          'tooMuch',
          'Amount Rs ${num(e.total)} looks too large',
          'رقم ${num(e.total)} روپے بہت زیادہ لگ رہی ہے',
        ),
      );
    }
    if (e.rate > 5000) {
      w.add(
        EntryWarning(
          'tooMuch',
          'Rate Rs ${num(e.rate)} looks too large',
          'ریٹ ${num(e.rate)} روپے بہت زیادہ لگ رہا ہے',
        ),
      );
    }
    if (e.type == EType.chillerTemp && (e.qty < -10 || e.qty > 30)) {
      w.add(
        EntryWarning(
          'tooMuch',
          'Chiller temperature ${num(e.qty)} C looks wrong',
          'چلر درجہ حرارت ${num(e.qty)} درست نہیں لگ رہا',
        ),
      );
    }
    final cust = customerById(e.customerId);
    if (e.type == EType.khataSale &&
        cust != null &&
        cust.dailyQty > 0 &&
        e.qty > cust.dailyQty * 3 &&
        e.qty > cust.dailyQty + 50) {
      w.add(
        EntryWarning(
          'tooMuch',
          '${num(e.qty)} kg is much more than ${cust.name} daily ${num(cust.dailyQty)} kg',
          '${num(e.qty)} کلو ${cust.name} کی روزانہ ${num(cust.dailyQty)} کلو سے بہت زیادہ ہے',
        ),
      );
    }
    final parsed = DateTime.tryParse(e.date);
    if (parsed == null) {
      w.add(
        const EntryWarning(
          'invalidDate',
          'Date is not correct',
          'تاریخ درست نہیں',
        ),
      );
    } else {
      final t = today ?? DateTime.now();
      if (DateTime(
        parsed.year,
        parsed.month,
        parsed.day,
      ).isAfter(DateTime(t.year, t.month, t.day))) {
        w.add(
          EntryWarning(
            'futureDate',
            'Date ${e.date} is in the future',
            'تاریخ ${e.date} آنے والے دن کی ہے',
          ),
        );
      }
    }
    if (!PayMode.all.contains(e.payMode)) {
      w.add(
        EntryWarning(
          'invalidPayMode',
          'Payment mode "${e.payMode}" is not known',
          'ادائیگی کا طریقہ درست نہیں',
        ),
      );
    }
    if ((e.type == EType.supplierPurchase || e.type == EType.supplierPayment) &&
        (e.refId == null || e.refId!.isEmpty)) {
      w.add(
        const EntryWarning(
          'missingRef',
          'Supplier is not selected',
          'سپلائر منتخب نہیں',
        ),
      );
    }
    // Duplicate: bilkul waisi hi entry pehle se maujood hai.
    final dup = entries.any(
      (x) =>
          x.id != e.id &&
          x.type == e.type &&
          x.date == e.date &&
          (x.session ?? '') == (e.session ?? '') &&
          x.shop == e.shop &&
          x.customerId == e.customerId &&
          x.dest == e.dest &&
          x.qty == e.qty &&
          x.rate == e.rate &&
          x.amount == e.amount,
    );
    if (dup) {
      w.add(
        const EntryWarning(
          'duplicate',
          'Same entry already exists for this date',
          'اسی تاریخ کی ایسی ہی انٹری پہلے سے موجود ہے',
        ),
      );
    }
    if (e.type == EType.attendance && _attendanceDuplicate(e) != null) {
      w.add(
        const EntryWarning(
          'duplicate',
          'Attendance already marked for this staff, date and session',
          'اس ملازم کی اس تاریخ اور وقت کی حاضری پہلے سے لگی ہے',
        ),
      );
    }
    // Chiller-out balance se zyada (edit ho to apni purani qty nikaal kar).
    if (e.type == EType.chillerOut && parsed != null) {
      final others = entries.where(
        (x) => x.id != e.id && x.date.compareTo(e.date) <= 0,
      );
      final balance =
          _sum(others.where((x) => x.type == EType.chillerIn), (x) => x.qty) -
          _sum(others.where((x) => x.type == EType.chillerOut), (x) => x.qty);
      if (e.qty > balance) {
        w.add(
          EntryWarning(
            'chillerOutOverBalance',
            'Chiller out ${num(e.qty)} kg is more than chiller balance ${num(balance)} kg',
            'چلر سے ${num(e.qty)} کلو نکالنا بیلنس ${num(balance)} کلو سے زیادہ ہے',
          ),
        );
      }
    }
    if (e.type == EType.wandaOut && parsed != null) {
      final others = entries.where(
        (x) => x.id != e.id && x.date.compareTo(e.date) <= 0,
      );
      final stock =
          _sum(others.where((x) => x.type == EType.wandaIn), (x) => x.qty) -
          _sum(others.where((x) => x.type == EType.wandaOut), (x) => x.qty);
      if (e.qty > stock) {
        w.add(
          EntryWarning(
            'wandaOutOverStock',
            'Wanda use ${num(e.qty)} kg is more than stock ${num(stock)} kg',
            'ونڈا استعمال ${num(e.qty)} کلو اسٹاک ${num(stock)} کلو سے زیادہ ہے',
          ),
        );
      }
    }
    return w;
  }

  bool hasEntryWarnings(DairyEntry e, {DateTime? today}) =>
      validateEntry(e, today: today).isNotEmpty;

  /// Customer ka total baqaya (opening + khata sale - payments), date tak.
  double customerBalance(String customerId, String upToDate) {
    final c = customerById(customerId);
    var bal = c?.openingBalance ?? 0;
    for (final e in upTo(upToDate).where((e) => e.customerId == customerId)) {
      if (e.type == EType.khataSale || e.type == EType.dahiSale) {
        bal += e.total;
      } else if (e.type == EType.payment) {
        bal -= e.total;
      }
    }
    return bal;
  }

  double customerTotalMilk(String customerId, String upToDate) => _sum(
    upTo(upToDate)
        .where((e) => e.customerId == customerId && e.type == EType.khataSale),
    (e) => e.qty,
  );
  double customerTotalAmount(String customerId, String upToDate) => _sum(
    upTo(upToDate).where(
      (e) =>
          e.customerId == customerId &&
          (e.type == EType.khataSale || e.type == EType.dahiSale),
    ),
    (e) => e.total,
  );
  double customerTotalPaid(String customerId, String upToDate) => _sum(
    upTo(upToDate)
        .where((e) => e.customerId == customerId && e.type == EType.payment),
    (e) => e.total,
  );

  List<DairyEntry> inRange(String from, String to) => entries
      .where((e) => e.date.compareTo(from) >= 0 && e.date.compareTo(to) <= 0)
      .toList();
  double rangeQty(String from, String to, String type) =>
      _sum(inRange(from, to).where((e) => e.type == type), (e) => e.qty);
  double rangeSaleAmount(String from, String to) => _sum(
    inRange(from, to).where(
      (e) =>
          e.type == EType.shopSale ||
          e.type == EType.khataSale ||
          e.type == EType.dahiSale,
    ),
    (e) => e.total,
  );
  double rangeUdhaar(String from, String to) {
    final khata = _sum(
      inRange(from, to).where(
        (e) =>
            e.type == EType.khataSale ||
            (e.type == EType.dahiSale && e.customerId != null),
      ),
      (e) => e.total,
    );
    final paid = _sum(
      inRange(from, to).where((e) => e.type == EType.payment),
      (e) => e.total,
    );
    return khata - paid;
  }

  /// Har 3 din baad chiller clear + hisab lazmi.
  bool chillerClearDue(String today) {
    final last = lastChillerClearDate;
    if (last == null) return false;
    final a = DateTime.tryParse(last);
    final b = DateTime.tryParse(today);
    if (a == null || b == null) return false;
    return b.difference(DateTime(a.year, a.month, a.day)).inDays >= 3;
  }

  String chillerPeriodStart(String today) {
    final last = DateTime.tryParse(lastChillerClearDate ?? '');
    final end = DateTime.tryParse(today) ?? DateTime.now();
    final start = last == null
        ? end.subtract(const Duration(days: 2))
        : DateTime(
            last.year,
            last.month,
            last.day,
          ).add(const Duration(days: 1));
    return dateKey(start.isAfter(end) ? end : start);
  }

  void markChillerCleared(String today) {
    lastChillerClearDate = today;
    _touchSettings();
    _save();
  }

  void ensureChillerCycleStart(String today) {
    if (lastChillerClearDate == null) {
      lastChillerClearDate = today;
      _touchSettings();
      _save();
    }
  }

  /// Mic position sirf is device ki hai (sync nahi hoti), is liye
  /// settings timestamp NAHI badalta warna doosre mobile ki settings
  /// purani values se overwrite ho sakti hain.
  void setMicPosition(double x, double y) {
    micX = x;
    micY = y;
    _save();
  }

  void updateCustomer(Customer c) {
    final i = customers.indexWhere((e) => e.id == c.id);
    if (i < 0) return;
    final old = customers[i];
    if (old.rate != c.rate) {
      rateHistory.add(
        '${dateKey(DateTime.now())} ${c.name}: Rs ${old.rate.round()} -> Rs ${c.rate.round()}',
      );
    }
    customers[i] = c.copyWith(
      updatedAt: _nextTimestamp(
        old.updatedAt.compareTo(c.updatedAt) > 0 ? old.updatedAt : c.updatedAt,
      ),
    );
    deletedIds.remove(c.id);
    _save();
  }

  /// Edit customer (updateCustomer ka doosra naam, archived mehfooz).
  void editCustomer(Customer c) => updateCustomer(c);

  double shopReceivedSession(String d, int shop, String session) => _sum(
    onDate(d).where(
      (e) =>
          e.type == EType.chillerOut &&
          e.dest == 'shop$shop' &&
          e.session == session,
    ),
    (e) => e.qty,
  );
  Map<double, List<double>> shopRateBreakdown(String d, int shop) {
    final m = <double, List<double>>{};
    for (final e in onDate(
      d,
    ).where((e) => e.type == EType.shopSale && e.shop == shop)) {
      final v = m.putIfAbsent(e.rate, () => [0, 0]);
      v[0] += e.qty;
      v[1] += e.total;
    }
    return m;
  }

  List<DairyEntry> expenseEntries(String d, {String? dest, int? shop}) =>
      onDate(d)
          .where(
            (e) =>
                e.type == EType.expense &&
                (dest == null || e.dest == dest) &&
                (shop == null || e.shop == shop),
          )
          .toList();
  double expensesFor(String d, {String? dest, int? shop}) =>
      _sum(expenseEntries(d, dest: dest, shop: shop), (e) => e.total);
  double totalSaleAmount(String d) => cashSaleAmount(d) + khataSaleAmount(d);
  double profit(String d) => totalSaleAmount(d) - expenses(d);
  double costPerKg(String d) =>
      farmTotal(d) > 0 ? expenses(d) / farmTotal(d) : 0;
  double cashClosing(String d) => totalCashReceived(d) - expenses(d);

  /// Farm doodh jo chiller mein enter nahi hua = leakage / hisab farq.
  double milkDifference(String d) => farmTotal(d) - chillerIn(d);
  double rangeExpenses(String from, String to) => _sum(
    inRange(from, to).where((e) => e.type == EType.expense),
    (e) => e.total,
  );
  double rangeProfit(String from, String to) =>
      rangeSaleAmount(from, to) - rangeExpenses(from, to);
  double customerRangeQty(String id, String from, String to) => _sum(
    inRange(
      from,
      to,
    ).where((e) => e.customerId == id && e.type == EType.khataSale),
    (e) => e.qty,
  );
  double customerRangeAmount(String id, String from, String to) => _sum(
    inRange(from, to).where(
      (e) =>
          e.customerId == id &&
          (e.type == EType.khataSale || e.type == EType.dahiSale),
    ),
    (e) => e.total,
  );
  double customerRangePaid(String id, String from, String to) => _sum(
    inRange(
      from,
      to,
    ).where((e) => e.customerId == id && e.type == EType.payment),
    (e) => e.total,
  );

  bool addStaff(Staff m) {
    final stamped = m.updatedAt.isEmpty
        ? m.copyWith(updatedAt: DateTime.now().toIso8601String())
        : m;
    final i = staff.indexWhere((x) => x.id == stamped.id);
    if (i >= 0) {
      staff[i] = stamped;
    } else {
      staff.add(stamped);
    }
    deletedIds.remove(stamped.id);
    _save();
    return true;
  }

  Staff? deleteStaff(String id) {
    final i = staff.indexWhere((e) => e.id == id);
    if (i < 0) return null;
    final removed = staff.removeAt(i);
    deletedIds[id] = _nextTimestamp(removed.updatedAt);
    _save();
    return removed;
  }

  bool updateStaff(Staff m) {
    final i = staff.indexWhere((e) => e.id == m.id);
    if (i < 0) return false;
    staff[i] = m.copyWith(
      updatedAt: _nextTimestamp(
        staff[i].updatedAt.compareTo(m.updatedAt) > 0
            ? staff[i].updatedAt
            : m.updatedAt,
      ),
    );
    deletedIds.remove(m.id);
    _save();
    return true;
  }

  void setWandaLowKg(double v) {
    if (v >= 0) {
      wandaLowKg = v;
      _touchSettings();
      _save();
    }
  }

  double wandaInQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.wandaIn), (e) => e.qty);
  double wandaOutQty(String d) =>
      _sum(onDate(d).where((e) => e.type == EType.wandaOut), (e) => e.qty);
  double wandaStock(String d) =>
      _sum(upTo(d).where((e) => e.type == EType.wandaIn), (e) => e.qty) -
      _sum(upTo(d).where((e) => e.type == EType.wandaOut), (e) => e.qty);
  bool wandaLow(String d) => wandaStock(d) <= wandaLowKg;

  List<DairyEntry> _staffMonth(String id, String monthPrefix, String type) =>
      entries
          .where(
            (e) =>
                e.customerId == id &&
                e.type == type &&
                e.date.startsWith(monthPrefix),
          )
          .toList();
  double staffPresentDays(String id, String monthPrefix) =>
      _sum(_staffMonth(id, monthPrefix, EType.attendance), (e) => e.qty);
  double staffAdvanceTotal(String id, String monthPrefix) =>
      _sum(_staffMonth(id, monthPrefix, EType.staffAdvance), (e) => e.total);
  double staffSalaryPaid(String id, String monthPrefix) =>
      _sum(_staffMonth(id, monthPrefix, EType.staffSalary), (e) => e.total);
  double staffPaid(String id, String monthPrefix) =>
      staffAdvanceTotal(id, monthPrefix) + staffSalaryPaid(id, monthPrefix);
  double staffEarned(String id, String monthPrefix) {
    var salary = 0.0;
    for (final m in staff) {
      if (m.id == id) salary = m.monthlySalary;
    }
    return salary / 30 * staffPresentDays(id, monthPrefix);
  }

  double staffBalance(String id, String monthPrefix) =>
      staffEarned(id, monthPrefix) - staffPaid(id, monthPrefix);

  double totalDues(String d) =>
      customers.fold(0.0, (a, c) => a + customerBalance(c.id, d));

  // ---- Multi-mobile sync ----
  Map<String, dynamic> exportSyncJson() {
    ensureDeviceId();
    return {
      'entries': entries.map((e) => e.toJson()).toList(),
      'customers': customers.map((c) => c.toJson()).toList(),
      'staff': staff.map((c) => c.toJson()).toList(),
      'suppliers': suppliers.map((c) => c.toJson()).toList(),
      'deletedIds': deletedIds,
      'wandaLowKg': wandaLowKg,
      'whatsappNumber': whatsappNumber,
      'reportWhatsappNumber': reportWhatsappNumber,
      'defaultRate': defaultRate,
      'lastChillerClearDate': lastChillerClearDate,
      'rateHistory': rateHistory,
      'settingsUpdatedAt': settingsUpdatedAt,
      // Anonymous install/device count (server endpoint coordinator
      // baad mein lagayega, payload abhi se tayyar hai).
      'deviceId': deviceId,
      'knownDeviceIds': knownDeviceIds,
      'installCount': installCount,
      'deviceCount': installCount,
    };
  }

  /// Doosre mobile ka data mila do: entries/customers/staff/suppliers
  /// id se union, har record ka NEWEST updatedAt jeet-ta hai (entry par
  /// createdAt fallback), tombstone sirf tab jeet-ta hai jab delete
  /// record ke aakhri edit/restore se naya ho. Attendance duplicate
  /// (same staff+date+session) merge par bhi ek reh jati hai.
  /// Kisi ki entry gum nahi hoti. Return: kuch tabdeel hua ya nahi.
  bool mergeRemote(Map<String, dynamic> j) {
    ensureDeviceId();
    final before = jsonEncode(exportSyncJson());
    final remoteDeleted = ((j['deletedIds'] as Map?) ?? {}).map(
      (k, v) => MapEntry('$k', '$v'),
    );
    remoteDeleted.forEach((id, ts) {
      final cur = deletedIds[id];
      if (cur == null || ts.compareTo(cur) > 0) deletedIds[id] = ts;
    });

    // Naya timestamp jeete; barabar ho to JSON compare se dono mobiles
    // ek hi copy chunein (convergence).
    T newest<T>(
      T cur,
      T remote,
      String Function(T) tsOf,
      Map<String, dynamic> Function(T) jsonOf,
    ) {
      final c = tsOf(remote).compareTo(tsOf(cur));
      if (c > 0) return remote;
      if (c < 0) return cur;
      return jsonEncode(jsonOf(remote)).compareTo(jsonEncode(jsonOf(cur))) > 0
          ? remote
          : cur;
    }

    Map<String, T> mergeList<T>(
      List<T> local,
      Object? rawRemote,
      T Function(Map<String, dynamic>) fromJson,
      String Function(T) idOf,
      String Function(T) tsOf,
      Map<String, dynamic> Function(T) jsonOf,
    ) {
      final byId = <String, T>{};
      for (final v in local) {
        final cur = byId[idOf(v)];
        byId[idOf(v)] = cur == null ? v : newest(cur, v, tsOf, jsonOf);
      }
      if (rawRemote is List) {
        for (final raw in rawRemote) {
          try {
            if (raw is! Map) continue;
            final v = fromJson(Map<String, dynamic>.from(raw));
            if (idOf(v).isEmpty) continue;
            final cur = byId[idOf(v)];
            byId[idOf(v)] = cur == null ? v : newest(cur, v, tsOf, jsonOf);
          } catch (_) {}
        }
      }
      // Tombstone sirf purane record ko uraye; restore/edit naya ho to
      // record jeete aur tombstone hat jaye.
      byId.removeWhere((id, v) {
        final tomb = deletedIds[id];
        if (tomb == null) return false;
        if (tsOf(v).isNotEmpty && tsOf(v).compareTo(tomb) >= 0) {
          deletedIds.remove(id);
          return false;
        }
        return true;
      });
      return byId;
    }

    final entryById = mergeList<DairyEntry>(
      entries,
      j['entries'],
      DairyEntry.fromJson,
      (e) => e.id,
      (e) => e.syncTimestamp,
      (e) => e.toJson(),
    );
    // Attendance double-count rok (do mobiles se same staff+date+session):
    // newest rakho, baaki hata kar tombstone lagao taake wapas na aayein.
    final attendanceSeen = <String, DairyEntry>{};
    for (final e
        in entryById.values.where((e) => e.type == EType.attendance).toList()) {
      final key = '${e.customerId}|${e.date}|${e.session ?? ''}';
      final cur = attendanceSeen[key];
      if (cur == null) {
        attendanceSeen[key] = e;
      } else {
        final winner = newest(
          cur,
          e,
          (x) => x.syncTimestamp,
          (x) => x.toJson(),
        );
        final loser = winner.id == cur.id ? e : cur;
        attendanceSeen[key] = winner;
        entryById.remove(loser.id);
        final tomb = winner.syncTimestamp.isNotEmpty
            ? winner.syncTimestamp
            : DateTime.now().toIso8601String();
        final curTomb = deletedIds[loser.id];
        if (curTomb == null || tomb.compareTo(curTomb) > 0) {
          deletedIds[loser.id] = tomb;
        }
      }
    }
    entries = entryById.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    customers = mergeList<Customer>(
      customers,
      j['customers'],
      Customer.fromJson,
      (c) => c.id,
      (c) => c.updatedAt,
      (c) => c.toJson(),
    ).values.toList();
    staff = mergeList<Staff>(
      staff,
      j['staff'],
      Staff.fromJson,
      (m) => m.id,
      (m) => m.updatedAt,
      (m) => m.toJson(),
    ).values.toList();
    suppliers = mergeList<Supplier>(
      suppliers,
      j['suppliers'],
      Supplier.fromJson,
      (m) => m.id,
      (m) => m.updatedAt,
      (m) => m.toJson(),
    ).values.toList();

    // Anonymous device count: known devices union.
    final remoteDevice = _s(j['deviceId']);
    if (remoteDevice.isNotEmpty && !knownDeviceIds.contains(remoteDevice)) {
      knownDeviceIds.add(remoteDevice);
    }
    if (j['knownDeviceIds'] is List) {
      for (final d in (j['knownDeviceIds'] as List)) {
        final id = '$d';
        if (id.isNotEmpty && !knownDeviceIds.contains(id)) {
          knownDeviceIds.add(id);
        }
      }
    }
    final remoteCount = _i(j['installCount']) ?? _i(j['deviceCount']) ?? 0;
    if (remoteCount > installCount) installCount = remoteCount;
    if (knownDeviceIds.length > installCount) {
      installCount = knownDeviceIds.length;
    }

    final remoteSettingsAt = _s(j['settingsUpdatedAt']);
    if (remoteSettingsAt.compareTo(settingsUpdatedAt) > 0) {
      settingsUpdatedAt = remoteSettingsAt;
      wandaLowKg = _d(j['wandaLowKg'], wandaLowKg);
      final wa = _sn(j['whatsappNumber']);
      if (wa != null && wa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
        whatsappNumber = wa;
      }
      final rwa = _sn(j['reportWhatsappNumber']);
      if (rwa != null && rwa.replaceAll(RegExp(r'[^0-9]'), '').length >= 10) {
        reportWhatsappNumber = rwa;
      }
      final rate = _d(j['defaultRate']);
      if (rate > 0) defaultRate = rate;
      lastChillerClearDate =
          _sn(j['lastChillerClearDate']) ?? lastChillerClearDate;
    }
    for (final h in (j['rateHistory'] as List? ?? [])) {
      if (!rateHistory.contains('$h')) rateHistory.add('$h');
    }
    final changed = jsonEncode(exportSyncJson()) != before;
    if (changed) {
      _applyingRemote = true;
      _save();
      _applyingRemote = false;
    }
    return changed;
  }

  void setSyncStatus(String status, {bool ok = false}) {
    syncStatus = status;
    if (ok) lastSyncAt = DateTime.now().toIso8601String();
    _applyingRemote = true;
    _save();
    _applyingRemote = false;
  }
}
