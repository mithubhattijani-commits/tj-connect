/// Voice/text assistant command parser for Mughal Dairy Milk.
///
/// Urdu script aur Roman Urdu dono samajhta hai, masalan:
///   "farm se subah 50 kilo doodh nikla"
///   "chiller mein dopahar 40 kilo dala" / "چلر سے شام ۲۰ کلو نکالا"
///   "shop par 20 kilo 180 rate becha" (ab sirf aik shop hai;
///   "shop 2" bole to bhi wahi shop samjha jata hai, warning ke sath)
///   "supplier Ahmed se 500 kilo wanda 120 rate khareeda"
///   "supplier Ahmed ko 50000 rupay jazzcash diye"
///   "din band karo asal cash 25000" / "chiller ka temperature 4 degree"
///   "chiller saaf kar diya"
///   "Ahmed ko 5 kilo doodh 170 rate khata"
///   "10 kilo doodh se 8 kilo dahi banai"
///   "Ahmed se 5000 rupay wasool hue"
///   "petrol par 2000 rupay kharcha"
///   "pichle 7 din ki report dikhao" / "دس دن کا حساب بتاؤ"
///
/// Pure Dart hai (Flutter dependency nahi), taake asaani se test ho.
/// [AssistantCommand.entryType] store.dart ke EType strings se 1:1 match
/// karta hai, aur [AssistantCommand.toEntryMap] seedha DairyEntry ke
/// fields deta hai. Save karne se pehle hamesha
/// [AssistantCommand.confirmation] user ko dikha kar confirm karna hai.
library;

/// Assistant kis qisam ka kaam samjha.
enum AssistantIntent {
  farmMilk,
  chillerIn,
  chillerOut,
  shopSale,
  khataSale,
  dahiMade,
  dahiSale,
  payment,
  expense,
  wandaIn,
  wandaOut,
  supplierPurchase,
  supplierPayment,
  dayClose,
  chillerTemp,
  chillerClean,
  report,
  unknown,
}

/// Din ka waqt. [value] store.dart ke session string se match karta hai.
enum AssistantSession {
  subah,
  dopahar,
  shaam;

  String get value => name;

  String get label => switch (this) {
    AssistantSession.subah => 'Subah',
    AssistantSession.dopahar => 'Dopahar',
    AssistantSession.shaam => 'Shaam',
  };
}

/// Khata customer, fuzzy name matching ke liye. App apne Customer records
/// se ye bana kar parser ko de.
class AssistantCustomer {
  const AssistantCustomer({
    required this.id,
    required this.name,
    this.rate = 180,
    this.aliases = const [],
  });

  final String id;
  final String name;

  /// Customer ka apna rate; command mein rate na ho to ye lagta hai.
  final double rate;

  /// Doosre naam / spellings, masalan Urdu script wala naam.
  final List<String> aliases;
}

/// Supplier, fuzzy name matching ke liye. App apne Supplier records
/// se ye bana kar parser ko de.
class AssistantSupplier {
  const AssistantSupplier({
    required this.id,
    required this.name,
    this.aliases = const [],
  });

  final String id;
  final String name;
  final List<String> aliases;
}

/// Fuzzy matching mein mila aik mumkin customer.
class AssistantCustomerCandidate {
  const AssistantCustomerCandidate({
    required this.customerId,
    required this.name,
    required this.score,
  });

  final String customerId;
  final String name;

  /// 0..1, zyada matlab zyada pakka match.
  final double score;
}

/// Save karne se pehle user ko dikhane wali confirmation summary.
class AssistantConfirmation {
  const AssistantConfirmation({
    required this.title,
    required this.lines,
    required this.missingFields,
    required this.requiresConfirmation,
  });

  final String title;

  /// Roman Urdu summary lines, aik aik karke dikhane ke liye.
  final List<String> lines;

  /// Jo maloomat abhi kam hai (codes, masalan 'qty', 'customer').
  final List<String> missingFields;

  /// Entry save karne wale commands par true; report/unknown par false.
  final bool requiresConfirmation;

  bool get isComplete => missingFields.isEmpty;

  /// Aik line wali summary, masalan bol kar sunane ke liye.
  String get summary => lines.join(' • ');

  String get confirmLabel => 'Theek hai, save karo';
  String get cancelLabel => 'Nahi, tabdeel karo';
}

/// Parse shuda command: intent + tamam fields + confirmation.
class AssistantCommand {
  const AssistantCommand({
    required this.intent,
    required this.rawText,
    required this.normalizedText,
    required this.confidence,
    this.qtyKg,
    this.rate,
    this.rateAssumed = false,
    this.amount,
    this.shop,
    this.session,
    this.customerId,
    this.customerName,
    this.customerMatchScore = 0,
    this.customerCandidates = const [],
    this.supplierId,
    this.supplierName,
    this.temperatureC,
    this.payMode = '',
    this.dest,
    this.milkUsedKg,
    this.reportDays,
    this.dateOffsetDays = 0,
    this.note = '',
    this.missingFields = const [],
    this.warnings = const [],
  });

  final AssistantIntent intent;
  final String rawText;

  /// Roman Urdu mein normalize ki hui command (debug/display ke liye).
  final String normalizedText;

  /// 0..1 andaza ke parser kitna sure hai.
  final double confidence;

  /// Doodh/dahi ki miqdar kg mein.
  final double? qtyKg;

  /// Rs per kg. Command mein na ho to customer/default rate lag sakta hai.
  final double? rate;

  /// True agar rate command mein nahi bola gaya, khud lagaya gaya.
  final bool rateAssumed;

  /// Payment/expense ki raqam, ya sale ka bola gaya total.
  final double? amount;

  /// Hamesha 1 (ab sirf aik shop hai) ya null jab shop bola hi nahi.
  /// "Shop 2" bolne par bhi 1 aata hai aur warnings mein note hota hai.
  final int? shop;
  final AssistantSession? session;
  final String? customerId;
  final String? customerName;
  final double customerMatchScore;

  /// Naam ambiguous ho to mumkin customers (score ke hisab se sorted).
  final List<AssistantCustomerCandidate> customerCandidates;

  /// Supplier purchase/payment mein matched supplier (entry ka refId).
  final String? supplierId;
  final String? supplierName;

  /// Chiller temperature (Celsius), sirf chillerTemp intent par.
  final double? temperatureC;

  /// cash/jazzcash/easypaisa/bank; khaali matlab bola nahi gaya
  /// (purani entries ki tarah cash samjha jaye).
  final String payMode;

  /// Chiller out ka dest: shop1/khata/dahi/wastage (shop2 band hai).
  final String? dest;

  /// Dahi banane mein istemal hua doodh (kg).
  final double? milkUsedKg;

  /// Report ke din, masalan 7 ya 10.
  final int? reportDays;

  /// 0 = aaj, -1 = kal (guzra hua), -2 = parso.
  final int dateOffsetDays;

  /// Expense ki tafseel, masalan 'petrol'.
  final String note;

  /// Kam maloomat ke codes: qty/session/shop/customer/supplier/amount/
  /// rate/days/temperature/chillerDirection/shopYaCustomer/intent.
  final List<String> missingFields;

  /// Roman Urdu warnings, masalan rate aam rates se alag hona.
  final List<String> warnings;

  bool get isComplete =>
      intent != AssistantIntent.unknown && missingFields.isEmpty;

  /// store.dart ke EType string se match; report/unknown par null.
  String? get entryType => switch (intent) {
    AssistantIntent.farmMilk => 'farm',
    AssistantIntent.chillerIn => 'chillerIn',
    AssistantIntent.chillerOut => 'chillerOut',
    AssistantIntent.shopSale => 'shopSale',
    AssistantIntent.khataSale => 'khataSale',
    AssistantIntent.dahiMade => 'dahiMade',
    AssistantIntent.dahiSale => 'dahiSale',
    AssistantIntent.payment => 'payment',
    AssistantIntent.expense => 'expense',
    AssistantIntent.wandaIn => 'wandaIn',
    AssistantIntent.wandaOut => 'wandaOut',
    AssistantIntent.supplierPurchase => 'supplierPurchase',
    AssistantIntent.supplierPayment => 'supplierPayment',
    AssistantIntent.dayClose => 'dayClose',
    AssistantIntent.chillerTemp => 'chillerTemp',
    AssistantIntent.chillerClean => 'chillerClean',
    AssistantIntent.report || AssistantIntent.unknown => null,
  };

  /// Kul raqam: bola gaya amount, warna qty x rate.
  double? get totalAmount {
    if (amount != null) return amount;
    if (qtyKg != null && rate != null) return qtyKg! * rate!;
    return null;
  }

  /// DairyEntry banane ke liye fields (id/date app khud de).
  Map<String, dynamic> toEntryMap() => {
    'type': entryType,
    // chillerTemp mein qty = temperature C (store contract), dayClose
    // mein amount = asal cash (expected cash app khud bhare).
    'qty': temperatureC ?? qtyKg ?? 0,
    'rate': rate ?? 0,
    'amount': amount ?? 0,
    'shop': shop,
    'customerId': customerId,
    'dest': dest,
    'session': session?.value,
    'milkUsed': milkUsedKg ?? 0,
    'note': note,
    'payMode': payMode,
    'refId': supplierId,
  };

  /// Save se pehle dikhane wali summary.
  AssistantConfirmation get confirmation {
    final lines = <String>[];
    if (dateOffsetDays != 0) {
      lines.add('Din: ${dateOffsetDays == -1 ? 'Kal' : 'Parso'}');
    }
    if (customerName != null) lines.add('Customer: $customerName');
    if (supplierName != null) lines.add('Supplier: $supplierName');
    if (shop != null) lines.add('Shop');
    if (dest != null && intent == AssistantIntent.chillerOut) {
      lines.add('Kahan gaya: ${_destLabel(dest!)}');
    }
    if (temperatureC != null) {
      lines.add('Temperature: ${_num(temperatureC!)} C');
    }
    if (qtyKg != null) lines.add('Miqdar: ${_num(qtyKg!)} kg');
    if (milkUsedKg != null) {
      lines.add('Doodh istemal: ${_num(milkUsedKg!)} kg');
    }
    if (session != null) lines.add('Waqt: ${session!.label}');
    if (rate != null &&
        (intent == AssistantIntent.shopSale ||
            intent == AssistantIntent.khataSale ||
            intent == AssistantIntent.dahiSale ||
            intent == AssistantIntent.supplierPurchase)) {
      lines.add(
        'Rate: Rs ${_num(rate!)}/kg${rateAssumed ? ' (khud lagaya)' : ''}',
      );
    }
    final total = totalAmount;
    if (total != null &&
        intent != AssistantIntent.farmMilk &&
        intent != AssistantIntent.chillerIn &&
        intent != AssistantIntent.chillerOut &&
        intent != AssistantIntent.dahiMade) {
      lines.add('Raqam: Rs ${_num(total)}');
    }
    if (payMode.isNotEmpty) lines.add('Payment mode: $payMode');
    if (note.isNotEmpty) lines.add('Tafseel: $note');
    if (intent == AssistantIntent.report && reportDays != null) {
      lines.add('Pichle $reportDays din ki report');
    }
    if (customerCandidates.length > 1 && customerId == null) {
      lines.add(
        'Customer pakka nahi, in mein se konsa? '
        '${customerCandidates.map((c) => c.name).join(', ')}',
      );
    }
    for (final w in warnings) {
      lines.add('Note: $w');
    }
    if (missingFields.isNotEmpty) {
      lines.add('Abhi chahiye: ${missingFields.map(_missingLabel).join(', ')}');
    }
    if (lines.isEmpty) lines.add('Command samajh nahi aayi, dobara bolen');
    return AssistantConfirmation(
      title: _title,
      lines: lines,
      missingFields: missingFields,
      requiresConfirmation:
          intent != AssistantIntent.report && intent != AssistantIntent.unknown,
    );
  }

  String get _title => switch (intent) {
    AssistantIntent.farmMilk => 'Farm ka doodh',
    AssistantIntent.chillerIn => 'Chiller mein dala',
    AssistantIntent.chillerOut => 'Chiller se nikala',
    AssistantIntent.shopSale => 'Shop sale',
    AssistantIntent.khataSale => 'Khata sale (udhaar)',
    AssistantIntent.dahiMade => 'Dahi banai',
    AssistantIntent.dahiSale => 'Dahi sale',
    AssistantIntent.payment => 'Payment wasool',
    AssistantIntent.expense => 'Kharcha',
    AssistantIntent.wandaIn => 'Wanda khareeda',
    AssistantIntent.wandaOut => 'Wanda istemal',
    AssistantIntent.supplierPurchase => 'Supplier se khareed',
    AssistantIntent.supplierPayment => 'Supplier ko payment',
    AssistantIntent.dayClose => 'Day close (asal cash)',
    AssistantIntent.chillerTemp => 'Chiller temperature',
    AssistantIntent.chillerClean => 'Chiller safai',
    AssistantIntent.report => 'Report',
    AssistantIntent.unknown => 'Samajh nahi aaya',
  };

  static String _destLabel(String d) => switch (d) {
    'shop1' => 'Shop',
    'khata' => 'Khata customer',
    'dahi' => 'Dahi ke liye',
    'wastage' => 'Kharab / zaya',
    _ => d,
  };

  static String _missingLabel(String code) => switch (code) {
    'qty' => 'miqdar (kg)',
    'session' => 'waqt (subah/dopahar/shaam)',
    'shop' => 'shop',
    'customer' => 'customer ka naam',
    'supplier' => 'supplier ka naam',
    'temperature' => 'temperature (degree)',
    'amount' => 'raqam (rupay)',
    'rate' => 'rate',
    'days' => 'kitne din (7 ya 10)',
    'chillerDirection' => 'chiller mein dala ya nikala',
    'shopYaCustomer' => 'shop number ya customer ka naam',
    'intent' => 'kaam ki qisam',
    'split' => 'aik waqt ki entry alag bolen',
    'rateYaTotal' => 'rate hai ya kul raqam',
    _ => code,
  };

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}

/// Aam rates (Rs/kg) jo business mein chalte hain.
const assistantKnownRates = <double>[160, 165, 170, 180, 200];

/// Convenience wrapper: aik command parse karo.
AssistantCommand parseAssistantCommand(
  String text, {
  List<AssistantCustomer> customers = const [],
  List<AssistantSupplier> suppliers = const [],
  double defaultRate = 180,
}) =>
    AssistantParser(defaultRate: defaultRate)
        .parse(text, customers: customers, suppliers: suppliers);

class AssistantParser {
  const AssistantParser({this.defaultRate = 180});

  /// Sale mein rate na bola jaye to ye lagta hai (confirmation mein
  /// 'khud lagaya' likha aata hai). 0 kar dein to rate lazmi manga jayega.
  final double defaultRate;

  AssistantCommand parse(
    String rawText, {
    List<AssistantCustomer> customers = const [],
    List<AssistantSupplier> suppliers = const [],
  }) {
    // Jaani wake word hata do, baqi command parse karo.
    final tokens = _tokenize(rawText)
        .where((w) => w != 'jaani' && w != 'jani')
        .toList();
    final normalized = tokens.join(' ');
    final warnings = <String>[];
    final missing = <String>[];

    bool has(String w) => tokens.contains(w);
    bool hasAny(Set<String> ws) => tokens.any(ws.contains);

    // --- session / date ---
    AssistantSession? session;
    if (has('subah')) {
      session = AssistantSession.subah;
    } else if (has('dopahar')) {
      session = AssistantSession.dopahar;
    } else if (has('shaam') || has('raat')) {
      session = AssistantSession.shaam;
    }
    var dateOffset = has('parso') ? -2 : (has('kal') ? -1 : 0);
    if (has('nahi') && has('aaj')) dateOffset = 0;

    // --- numbers ---
    final spans = _numberSpans(tokens);

    // --- shop (ab sirf aik shop hai) ---
    // "shop"/"dukaan" bolna hi kaafi hai, number lazmi nahi. "Shop 2" ya
    // "doosri dukaan" bole to bhi wahi aik shop samjho, lekin warning
    // do taake confirmation par user check kar le. Shop ke sath wala
    // 1/2 number miqdar nahi banta.
    int? shop;
    var shopTwoSaid = false;
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if ((t == 'doosri' || t == 'doosra' || t == 'dusri') &&
          i + 1 < tokens.length &&
          _shopWords.contains(tokens[i + 1])) {
        shop = 1;
        shopTwoSaid = true;
      } else if (_shopWords.contains(t)) {
        shop = 1;
        for (final sp in spans) {
          if (sp.start == i + 1 && (sp.value == 1 || sp.value == 2)) {
            sp.used = true;
            if (sp.value == 2) shopTwoSaid = true;
          }
        }
      } else if (t == 'number' && i > 0 && shop != null) {
        for (final sp in spans) {
          if (sp.end == i && (sp.value == 1 || sp.value == 2)) {
            sp.used = true;
            if (sp.value == 2) shopTwoSaid = true;
          }
        }
      }
    }
    if (shopTwoSaid) {
      warnings.add(
        'Ab sirf aik shop hai; Shop 2 ko wahi shop samjha hai, '
        'confirm kar lein',
      );
    }

    // --- customer fuzzy match ---
    final match = _matchCustomer(tokens, customers);
    final customer = match.customer;

    // Supplier bhi usi fuzzy matcher se (AssistantCustomer bana kar).
    final supplierMatch = _matchCustomer(
      tokens,
      suppliers
          .map(
            (x) =>
                AssistantCustomer(id: x.id, name: x.name, aliases: x.aliases),
          )
          .toList(),
    );
    final supplier = supplierMatch.customer;

    // Payment mode: cash/jazzcash/easypaisa/bank.
    var payMode = '';
    if (hasAny({'jazzcash', 'jazz'})) {
      payMode = 'jazzcash';
    } else if (hasAny({'easypaisa', 'easy'})) {
      payMode = 'easypaisa';
    } else if (has('bank')) {
      payMode = 'bank';
    } else if (has('cash')) {
      payMode = 'cash';
    }

    // --- keyword groups ---
    final isReportWord = has('report') || (has('hisab') && !has('kilo'));
    final isExpenseWord = hasAny({'kharcha', 'expense'});
    final isDahi = has('dahi');
    final isChiller = has('chiller');
    final isFarm = hasAny({'farm', 'bhains', 'bhainson', 'buffalo'});
    final saleVerb = hasAny({'becha', 'bechi', 'bika', 'farokht', 'sale'});
    final chillerInVerb = hasAny({'dala', 'dali', 'jama', 'in'});
    final chillerOutVerb = hasAny({
      'nikala',
      'nikali',
      'bheja',
      'bheji',
      'pohnchaya',
      'out',
    });
    final moneyWord = hasAny({'paisay', 'raqam', 'rupay', 'payment'});
    final paymentVerb = hasAny({
      'wasool',
      'adaigi',
      'payment',
      'mile',
      'mila',
      'jama',
    });
    final isKhataWord = hasAny({'khata', 'udhaar', 'gahak', 'customer'});
    final isWanda = has('wanda');
    final wandaBuyVerb = hasAny({
      'liya',
      'khareeda',
      'khareedi',
      'mangwaya',
      'aaya',
    });
    final wandaUseVerb = hasAny({
      'khilaya',
      'khilayi',
      'dala',
      'dali',
      'istemal',
    });
    final isSupplierWord = has('supplier') || supplier != null;
    final isDayClose =
        hasAny({'dayclose', 'close'}) ||
        (has('band') && hasAny({'cash', 'din', 'hisab'})) ||
        (has('cash') && hasAny({'gina', 'ginti', 'band'}));
    final isTemp =
        isChiller && hasAny({'temperature', 'temp', 'degree', 'darja'});
    final isClean =
        isChiller && hasAny({'saaf', 'safai', 'clean', 'dhoya', 'dhoi'});

    // --- intent ---
    var intent = AssistantIntent.unknown;
    if (isDayClose) {
      intent = AssistantIntent.dayClose;
    } else if (isTemp) {
      intent = AssistantIntent.chillerTemp;
    } else if (isClean) {
      intent = AssistantIntent.chillerClean;
    } else if (isSupplierWord &&
        !has('kilo') &&
        hasAny({'diye', 'di', 'adaigi', 'payment', 'bheje', 'bheja'}) &&
        (moneyWord || hasAny({'diye', 'adaigi', 'payment'}))) {
      intent = AssistantIntent.supplierPayment;
    } else if (isSupplierWord &&
        (wandaBuyVerb || hasAny({'khareeda', 'liya', 'mangwaya'})) &&
        (isWanda || has('kilo') || moneyWord)) {
      intent = AssistantIntent.supplierPurchase;
    } else if (isReportWord &&
        (spans.any((s) => _nextIs(tokens, s, {'din', 'roz'})) ||
            has('hafta') ||
            !isExpenseWord)) {
      intent = AssistantIntent.report;
    } else if (isExpenseWord) {
      intent = AssistantIntent.expense;
    } else if (isWanda && wandaUseVerb && !wandaBuyVerb) {
      intent = AssistantIntent.wandaOut;
    } else if (isWanda) {
      intent = AssistantIntent.wandaIn;
    } else if (!saleVerb &&
        (hasAny({'wasool', 'adaigi', 'payment'}) ||
            (moneyWord && paymentVerb) ||
            (customer != null &&
                hasAny({'diye', 'mile', 'mila'}) &&
                !has('kilo') &&
                !has('doodh')))) {
      intent = AssistantIntent.payment;
    } else if (isChiller && chillerOutVerb && !saleVerb) {
      intent = AssistantIntent.chillerOut;
    } else if (isDahi && hasAny({'banai', 'banaya', 'jamai', 'bani'})) {
      intent = AssistantIntent.dahiMade;
    } else if (isDahi && (saleVerb || shop != null || customer != null)) {
      intent = AssistantIntent.dahiSale;
    } else if (isDahi) {
      intent = AssistantIntent.dahiMade;
      warnings.add('Dahi banai ya bechi, pakka nahi; banai samjha hai');
    } else if (isChiller && chillerOutVerb && !saleVerb) {
      intent = AssistantIntent.chillerOut;
    } else if (isChiller && (chillerInVerb || has('mein'))) {
      intent = AssistantIntent.chillerIn;
    } else if (isChiller && shop != null) {
      intent = AssistantIntent.chillerOut;
    } else if (isChiller) {
      intent = AssistantIntent.unknown;
      missing.add('chillerDirection');
    } else if (shop != null &&
        hasAny({'aaya', 'pohnchaya', 'received'}) &&
        !saleVerb) {
      // "Jaani shop 1 subah 20 kilo doodh aaya" = shop received (chiller out)
      intent = AssistantIntent.chillerOut;
    } else if (customer != null &&
            hasAny({'kilo', 'doodh', 'diya', 'di', 'gaya', 'bheja'}) &&
            !hasAny({'par', 'se'}) ||
        (customer != null && isKhataWord)) {
      // Naam wala customer ho to khata hai, shop sale nahi:
      // "Ahmed ko 5 kilo diya" shop par khade ho kar bhi khata hai.
      intent = AssistantIntent.khataSale;
    } else if (shop != null && (saleVerb || has('kilo') || has('doodh'))) {
      intent = AssistantIntent.shopSale;
    } else if (isFarm) {
      intent = AssistantIntent.farmMilk;
    } else if (match.candidates.isNotEmpty &&
        hasAny({'kilo', 'doodh', 'diya', 'di'})) {
      intent = AssistantIntent.khataSale;
    } else if (isKhataWord ||
        (customer != null &&
            hasAny({'kilo', 'doodh', 'diya', 'di', 'becha'}))) {
      intent = AssistantIntent.khataSale;
    } else if (saleVerb) {
      intent = AssistantIntent.unknown;
      missing.add('shopYaCustomer');
    }

    // --- numbers classify ---
    double? qty;
    double? rate;
    double? amount;
    double? milkUsed;
    int? reportDays;
    var gramTotal = 0.0;
    final qtySpans = <_Span>[];
    final bareSpans = <_Span>[];

    for (final s in spans) {
      if (s.used) continue;
      final next = s.end < tokens.length ? tokens[s.end] : null;
      final next2 = s.end + 1 < tokens.length ? tokens[s.end + 1] : null;
      final prev = s.start > 0 ? tokens[s.start - 1] : null;
      if (next == 'din' || next == 'roz') {
        reportDays = s.value.round();
        s.used = true;
      } else if (next == 'gram') {
        gramTotal += s.value / 1000;
        s.used = true;
      } else if (prev == 'rate' ||
          next == 'rate' ||
          (next == 'rupay' && (next2 == 'kilo' || next2 == 'rate'))) {
        rate ??= s.value;
        s.used = true;
      } else if (_qtyUnits.contains(next)) {
        qtySpans.add(s);
        s.used = true;
      } else if (next == 'rupay' || prev == 'rupay' || prev == 'rs') {
        amount ??= s.value;
        s.used = true;
      } else {
        bareSpans.add(s);
      }
    }
    if (has('hafta') && reportDays == null) reportDays = 7;

    double? temperatureC;
    if (intent == AssistantIntent.chillerTemp) {
      // Pehla number hi temperature hai (degree ke sath ya baghair).
      final cand = [...qtySpans, ...bareSpans.where((x) => !x.used)]
        ..sort((a, b) => a.start.compareTo(b.start));
      if (cand.isNotEmpty) temperatureC = cand.first.value;
      if (temperatureC != null && temperatureC > 30) {
        warnings.add(
          'Temperature ${temperatureC.toInt()} C zyada lagta hai, '
          'check karein',
        );
      }
    }

    final milkIntent = switch (intent) {
      AssistantIntent.farmMilk ||
      AssistantIntent.chillerIn ||
      AssistantIntent.chillerOut ||
      AssistantIntent.shopSale ||
      AssistantIntent.khataSale ||
      AssistantIntent.dahiMade ||
      AssistantIntent.dahiSale ||
      AssistantIntent.wandaIn ||
      AssistantIntent.wandaOut ||
      AssistantIntent.supplierPurchase => true,
      _ => false,
    };

    if (milkIntent) {
      // Known-rate bare number (160/165/170/180/200) sale mein rate hai,
      // miqdar nahi, jab tak kilo sath na bola gaya ho.
      if (rate == null &&
          (intent == AssistantIntent.shopSale ||
              intent == AssistantIntent.khataSale ||
              intent == AssistantIntent.dahiSale)) {
        for (final s in bareSpans) {
          if (assistantKnownRates.contains(s.value)) {
            rate = s.value;
            s.used = true;
            break;
          }
        }
      }
      final qtyCandidates = [...qtySpans, ...bareSpans.where((s) => !s.used)]
        ..sort((a, b) => a.start.compareTo(b.start));
      if (has('nahi')) {
        final nahiIdx = tokens.indexOf('nahi');
        final after = qtyCandidates.where((c) => c.start > nahiIdx).toList();
        if (after.isNotEmpty) {
          qtyCandidates
            ..clear()
            ..addAll(after);
        }
      }
      if (qtyCandidates.isNotEmpty) {
        if (intent == AssistantIntent.dahiMade && qtyCandidates.length > 1) {
          // Jo miqdar 'dahi' ke sab se qareeb hai wo dahi hai, doosri
          // istemal hua doodh. "10 kilo doodh se 8 kilo dahi banai".
          final dahiIdx = tokens.indexOf('dahi');
          qtyCandidates.sort(
            (a, b) =>
                (a.start - dahiIdx).abs().compareTo((b.start - dahiIdx).abs()),
          );
          qty = qtyCandidates.first.value;
          milkUsed = qtyCandidates[1].value;
        } else {
          qty = qtyCandidates.first.value;
          // Doosra bare number sale ka total ho sakta hai.
          if (amount == null && qtyCandidates.length > 1) {
            final extra = qtyCandidates[1];
            if (extra.value > 50) amount = extra.value;
          }
        }
      }
      if (gramTotal > 0) qty = (qty ?? 0) + gramTotal;
      // Sale ka total bola gaya ho aur rate na ho to rate nikaal lo.
      if (rate == null && amount != null && qty != null && qty > 0) {
        rate = amount / qty;
      }
    } else if (intent == AssistantIntent.payment ||
        intent == AssistantIntent.expense ||
        intent == AssistantIntent.supplierPayment ||
        intent == AssistantIntent.dayClose) {
      if (amount == null && bareSpans.isNotEmpty) {
        // Sab se bari bare raqam lo (chhota number aksar shop/din hota hai).
        amount = bareSpans.map((s) => s.value).reduce((a, b) => a > b ? a : b);
      }
      if (amount == null && qtySpans.isNotEmpty) {
        amount = qtySpans.first.value;
      }
    } else if (intent == AssistantIntent.report) {
      if (reportDays == null) {
        for (final s in bareSpans) {
          if (s.value == 7 || s.value == 10) {
            reportDays = s.value.toInt();
            break;
          }
        }
      }
    }

    // --- rate default / validation ---
    var rateAssumed = false;
    final saleIntent =
        intent == AssistantIntent.shopSale ||
        intent == AssistantIntent.khataSale ||
        intent == AssistantIntent.dahiSale;
    if (saleIntent && rate == null) {
      final fallback = customer?.rate ?? defaultRate;
      if (fallback > 0) {
        rate = fallback;
        rateAssumed = true;
      }
    }
    if (rate != null &&
        saleIntent &&
        !assistantKnownRates.contains(rate) &&
        amount == null) {
      warnings.add(
        'Rate Rs ${rate.toInt()} aam rates (160/165/170/180/200) se alag hai',
      );
    }

    // --- dest (chiller out) ---
    String? dest;
    if (intent == AssistantIntent.expense) {
      dest = shop != null ? 'shop1' : (isFarm ? 'farm' : 'general');
    }
    if (intent == AssistantIntent.chillerOut) {
      if (shop != null) {
        dest = 'shop1';
      } else if (hasAny({'kharab', 'zaya', 'wastage'})) {
        dest = 'wastage';
      } else if (isDahi) {
        dest = 'dahi';
      } else if (match.candidates.isNotEmpty &&
          hasAny({'kilo', 'doodh', 'diya', 'di'})) {
        intent = AssistantIntent.khataSale;
      } else if (isKhataWord || customer != null) {
        dest = 'khata';
      }
    }

    // --- note (expense ki tafseel waghera) ---
    var note = '';
    if (intent == AssistantIntent.expense) {
      final nameTokens = customer == null
          ? const <String>{}
          : _nameTokens(customer.name);
      note = tokens
          .where(
            (t) =>
                !_stopwords.contains(t) &&
                !nameTokens.contains(t) &&
                !_isNumberToken(t),
          )
          .join(' ');
    }

    // Chiller/shop-received mein waqt na bola ho to abhi ka waqt
    // khud laga do (confirmation mein dikhega), entry roko mat.
    if (session == null &&
        (intent == AssistantIntent.chillerIn ||
            intent == AssistantIntent.chillerOut ||
            intent == AssistantIntent.chillerTemp ||
            intent == AssistantIntent.chillerClean)) {
      final h = DateTime.now().hour;
      session = h < 12
          ? AssistantSession.subah
          : (h < 17 ? AssistantSession.dopahar : AssistantSession.shaam);
      warnings.add(
        'Waqt nahi bola, abhi ka waqt (${session.label}) lagaya hai',
      );
    }
    if (has('kal')) {
      warnings.add('Kal ka matlab guzishta kal samjha hai');
    }
    if (qty != null && qty > 2000) {
      warnings.add(
        'Miqdar ${qty.toInt()} kg bohat zyada lagti hai, check karein',
      );
    }

    final sessionWords = tokens
        .where((t) => t == 'subah' || t == 'dopahar' || t == 'shaam')
        .toSet();
    if (sessionWords.length > 1) {
      warnings.add('Do waqt bole gaye hain, aik aik karke entry karein');
      missing.add('split');
    }
    if (rate != null &&
        amount != null &&
        qty != null &&
        qty > 0 &&
        (rate < 50 || rate > 500)) {
      warnings.add('Rate hai ya kul raqam, pakka nahi');
      missing.add('rateYaTotal');
    }
    // --- missing fields ---
    switch (intent) {
      case AssistantIntent.farmMilk:
        if (qty == null) missing.add('qty');
      case AssistantIntent.chillerIn:
      case AssistantIntent.chillerOut:
        if (qty == null) missing.add('qty');
      case AssistantIntent.shopSale:
        if (shop == null) missing.add('shop');
        if (qty == null) missing.add('qty');
        if (rate == null) missing.add('rate');
      case AssistantIntent.khataSale:
        if (customer == null) missing.add('customer');
        if (qty == null) missing.add('qty');
        if (rate == null) missing.add('rate');
      case AssistantIntent.dahiMade:
        if (qty == null) missing.add('qty');
      case AssistantIntent.dahiSale:
        if (qty == null) missing.add('qty');
        if (shop == null && customer == null) {
          missing.add('shopYaCustomer');
        }
        if (rate == null) missing.add('rate');
      case AssistantIntent.payment:
        if (customer == null) missing.add('customer');
        if (amount == null) missing.add('amount');
      case AssistantIntent.expense:
        if (amount == null) missing.add('amount');
      case AssistantIntent.wandaIn:
      case AssistantIntent.wandaOut:
        if (qty == null) missing.add('qty');
      case AssistantIntent.supplierPurchase:
        if (supplier == null) missing.add('supplier');
        if (qty == null && amount == null) missing.add('qty');
      case AssistantIntent.supplierPayment:
        if (supplier == null) missing.add('supplier');
        if (amount == null) missing.add('amount');
      case AssistantIntent.dayClose:
        if (amount == null) missing.add('amount');
      case AssistantIntent.chillerTemp:
        if (temperatureC == null) missing.add('temperature');
      case AssistantIntent.chillerClean:
        break;
      case AssistantIntent.report:
        if (reportDays == null) missing.add('days');
      case AssistantIntent.unknown:
        if (missing.isEmpty) missing.add('intent');
        if (qty == null && amount == null) missing.add('qty');
    }
    if (match.ambiguous) {
      warnings.add('Customer ka naam do customers se milta hai');
    }

    // --- confidence ---
    var confidence = intent == AssistantIntent.unknown ? 0.25 : 0.55;
    if (qty != null ||
        amount != null ||
        reportDays != null ||
        temperatureC != null ||
        intent == AssistantIntent.chillerClean) {
      confidence += 0.2;
    }
    if (session != null || shop != null) confidence += 0.1;
    if (customer != null) confidence += 0.1 * match.score;
    if (missing.isNotEmpty) confidence -= 0.1;
    confidence = confidence.clamp(0.05, 0.98);

    return AssistantCommand(
      intent: intent,
      rawText: rawText,
      normalizedText: normalized,
      confidence: confidence,
      qtyKg: qty,
      rate: saleIntent || intent == AssistantIntent.supplierPurchase
          ? rate
          : null,
      rateAssumed: rateAssumed,
      amount: amount,
      shop: shop,
      session: session,
      // Supplier command mein wahi naam customer bhi match ho sakta
      // hai; confirmation mein sirf supplier dikhao, aur ulta bhi.
      customerId:
          intent == AssistantIntent.supplierPurchase ||
              intent == AssistantIntent.supplierPayment
          ? null
          : customer?.id,
      customerName:
          intent == AssistantIntent.supplierPurchase ||
              intent == AssistantIntent.supplierPayment
          ? null
          : customer?.name,
      customerMatchScore: match.score,
      customerCandidates: match.candidates,
      supplierId:
          intent == AssistantIntent.supplierPurchase ||
              intent == AssistantIntent.supplierPayment
          ? supplier?.id
          : null,
      supplierName:
          intent == AssistantIntent.supplierPurchase ||
              intent == AssistantIntent.supplierPayment
          ? supplier?.name
          : null,
      temperatureC: temperatureC,
      payMode: payMode,
      dest: dest,
      milkUsedKg: milkUsed,
      reportDays: reportDays,
      dateOffsetDays: dateOffset,
      note: note,
      missingFields: missing,
      warnings: warnings,
    );
  }

  // ---------------------------------------------------------------------
  // Tokenizing / normalization
  // ---------------------------------------------------------------------

  static const _shopWords = {'shop', 'dukaan'};

  static const _qtyUnits = {'kilo', 'kg', 'litre', 'liter'};

  static List<String> _tokenize(String raw) {
    var s = raw.toLowerCase();
    // Urdu/Arabic-Indic digits -> ASCII, decimal separator -> '.'
    final buf = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x06F0 && r <= 0x06F9) {
        buf.writeCharCode(0x30 + r - 0x06F0); // ۰-۹
      } else if (r >= 0x0660 && r <= 0x0669) {
        buf.writeCharCode(0x30 + r - 0x0660); // ٠-٩
      } else if (r == 0x066B) {
        buf.write('.'); // ٫
      } else if (r >= 0x064B && r <= 0x0652 || r == 0x0640 || r == 0x200C) {
        // diacritics / tatweel / ZWNJ: drop
      } else {
        buf.writeCharCode(r);
      }
    }
    s = buf.toString().replaceAllMapped(
      RegExp(r'(\d),(\d{3})\b'),
      (m) => '${m[1]}${m[2]}',
    );
    // Arabic-script variants -> Urdu forms
    s = s
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('ة', 'ہ')
        .replaceAll('ؤ', 'و');
    // "shop1" / "20kilo" -> alag tokens
    s = s.replaceAllMapped(
      RegExp(r'(\p{L})(\d)', unicode: true),
      (m) => '${m[1]} ${m[2]}',
    );
    s = s.replaceAllMapped(
      RegExp(r'(\d)(\p{L})', unicode: true),
      (m) => '${m[1]} ${m[2]}',
    );
    final parts = s.split(RegExp(r'[^\p{L}\p{N}.]+', unicode: true));
    final tokens = <String>[];
    for (final p in parts) {
      final t = p.replaceAll(RegExp(r'^\.+|\.+$'), '');
      if (t.isEmpty) continue;
      tokens.add(_canonical(t));
    }
    return tokens;
  }

  /// Urdu script lafz ya Roman variant -> canonical Roman token.
  static String _canonical(String t) => _urduWords[t] ?? _romanVariants[t] ?? t;

  static const _romanVariants = <String, String>{
    'dudh': 'doodh',
    'dood': 'doodh',
    'chilar': 'chiller',
    'chillr': 'chiller',
    'dukan': 'dukaan',
    'dokan': 'dukaan',
    'dukaan': 'dukaan',
    'sabah': 'subah',
    'morning': 'subah',
    'dupahar': 'dopahar',
    'dopehar': 'dopahar',
    'afternoon': 'dopahar',
    'sham': 'shaam',
    'evening': 'shaam',
    'night': 'raat',
    'khaata': 'khata',
    'khate': 'khata',
    'khatay': 'khata',
    'udhar': 'udhaar',
    'bech': 'becha',
    'bechay': 'becha',
    'biki': 'bechi',
    'sold': 'becha',
    'farokht': 'farokht',
    'daala': 'dala',
    'daali': 'dali',
    'dalo': 'dala',
    'nikaala': 'nikala',
    'nikaali': 'nikali',
    'nikalo': 'nikala',
    'bhej': 'bheja',
    'bhejo': 'bheja',
    'banaya': 'banaya',
    'banaai': 'banai',
    'banaee': 'banai',
    'jamaai': 'jamai',
    'kharch': 'kharcha',
    'kharchay': 'kharcha',
    'expense': 'expense',
    'wasuli': 'wasool',
    'vasool': 'wasool',
    'rupay': 'rupay',
    'rupees': 'rupay',
    'rupee': 'rupay',
    'rs': 'rupay',
    'paisay': 'paisay',
    'paise': 'paisay',
    'paisy': 'paisay',
    'kilogram': 'kilo',
    'kgs': 'kilo',
    'liters': 'litre',
    'litres': 'litre',
    'grams': 'gram',
    'dinon': 'din',
    'days': 'din',
    'day': 'din',
    'report': 'report',
    'riport': 'report',
    'hisaab': 'hisab',
    'bhenson': 'bhainson',
    'bhens': 'bhains',
    'gahak': 'gahak',
    'grahak': 'gahak',
    'narkh': 'rate',
    'pohncha': 'pohnchaya',
    'pohnchaye': 'pohnchaya',
    'wastage': 'wastage',
    'jaani': 'jaani',
    'jani': 'jaani',
    'shap': 'shop',
    'shoppe': 'shop',
    'chiler': 'chiller',
    'chillar': 'chiller',
    'doodhh': 'doodh',
    'dhahi': 'dahi',
    'dayhi': 'dahi',
    'kharchaa': 'kharcha',
    'kharca': 'kharcha',
    'seel': 'sale',
    'sel': 'sale',
    'aayaa': 'aaya',
    'aya': 'aaya',
    'pohnchaa': 'pohnchaya',
    'wanda': 'wanda',
    'bijli': 'bijli',
    'diesel': 'diesel',
    'khilaya': 'khilaya',
    'khareeda': 'khareeda',
    'liya': 'liya',
    'mangwaya': 'mangwaya',
    'istemal': 'istemal',
    'supplier': 'supplier',
    'saplayer': 'supplier',
    'thekedar': 'supplier',
    'cash': 'cash',
    'naqad': 'cash',
    'jazzcash': 'jazzcash',
    'easypaisa': 'easypaisa',
    'bank': 'bank',
    'band': 'band',
    'close': 'close',
    'dayclose': 'dayclose',
    'gina': 'gina',
    'ginti': 'ginti',
    'temperature': 'temperature',
    'temp': 'temp',
    'degree': 'degree',
    'darja': 'darja',
    'saaf': 'saaf',
    'safai': 'safai',
    'clean': 'clean',
    'dhoya': 'dhoya',
    'asal': 'asal',
    'bheje': 'bheje',
    'saadhe': 'saadhe',
    'sarhe': 'saadhe',
    'paune': 'paune',
    'sawa': 'sawa',
    'gaya': 'gaya',
    'vich': 'mein',
    'paya': 'dala',
    'ditta': 'diya',
    'veeh': 'bees',
    'chaar': 'char',
    'dus': 'das',
    'ikkis': 'ikkees',
    'baais': 'baees',
    'nahi': 'nahi',
    'nahin': 'nahi',
  };

  static const _urduWords = <String, String>{
    'فارم': 'farm', 'چلر': 'chiller', 'دودھ': 'doodh', 'دکان': 'dukaan',
    'کھاتہ': 'khata', 'دہی': 'dahi', 'صبح': 'subah', 'دوپہر': 'dopahar',
    'شام': 'shaam', 'رات': 'raat', 'کلو': 'kilo', 'لیٹر': 'litre',
    'گرام': 'gram', 'روپے': 'rupay', 'روپیہ': 'rupay', 'ریٹ': 'rate',
    'نرخ': 'rate', 'فروخت': 'farokht', 'بیچا': 'becha', 'بیچی': 'bechi',
    'بکا': 'bika', 'ڈالا': 'dala', 'ڈالی': 'dali', 'نکالا': 'nikala',
    'نکالی': 'nikali', 'نکلا': 'nikla', 'بھیجا': 'bheja', 'بھیجی': 'bheji',
    'بنائی': 'banai', 'بنایا': 'banaya', 'جمائی': 'jamai', 'بنی': 'bani',
    'خرچہ': 'kharcha', 'خرچ': 'kharch', 'ادائیگی': 'adaigi',
    'وصول': 'wasool', 'ملے': 'mile', 'ملا': 'mila', 'دیے': 'diye',
    'دیا': 'diya', 'دی': 'di', 'رپورٹ': 'report', 'حساب': 'hisab',
    'دن': 'din', 'دنوں': 'din', 'پچھلے': 'pichle', 'گزشتہ': 'pichle',
    'آج': 'aaj', 'کل': 'kal', 'پرسوں': 'parso', 'بھینس': 'bhains',
    'بھینسوں': 'bhainson', 'ادھار': 'udhaar', 'گاہک': 'gahak',
    'کسٹمر': 'customer', 'پیسے': 'paisay', 'رقم': 'raqam', 'میں': 'mein',
    'سے': 'se', 'کو': 'ko', 'پر': 'par', 'کا': 'ka', 'کی': 'ki',
    'کے': 'ke', 'نے': 'ne', 'اور': 'aur', 'نمبر': 'number',
    'پہلی': 'pehli', 'دوسری': 'doosri', 'پہلا': 'pehla', 'دوسرا': 'doosra',
    'خراب': 'kharab', 'ضائع': 'zaya', 'جمع': 'jama', 'آیا': 'aaya',
    'گئی': 'gayi', 'گیا': 'gaya', 'ہوا': 'hua', 'ہوئے': 'hue',
    'کرو': 'karo', 'بناؤ': 'banao', 'دکھاؤ': 'dikhao', 'بتاؤ': 'batao',
    'ہفتہ': 'hafta', 'ہفتے': 'hafta', 'جانی': 'jaani', 'شاپ': 'shop',
    'ونڈا': 'wanda', 'بجلی': 'bijli', 'ڈیزل': 'diesel', 'مزدوری': 'labour',
    // Urdu number words
    'ایک': 'aik', 'دو': 'do', 'تین': 'teen', 'چار': 'char', 'پانچ': 'paanch',
    'چھ': 'chhe', 'سات': 'saat', 'آٹھ': 'aath', 'نو': 'nau', 'دس': 'das',
    'گیارہ': 'gyarah', 'بارہ': 'barah', 'تیرہ': 'terah', 'چودہ': 'chaudah',
    'پندرہ': 'pandrah', 'سولہ': 'solah', 'سترہ': 'satrah', 'اٹھارہ': 'atharah',
    'انیس': 'unnees', 'بیس': 'bees', 'اکیس': 'ikkees', 'بائیس': 'baees',
    'تیئیس': 'teees', 'چوبیس': 'chaubees', 'پچیس': 'pachchees',
    'چھبیس': 'chhabbees', 'ستائیس': 'sattaees', 'اٹھائیس': 'athaaees',
    'انتیس': 'untees', 'تیس': 'tees', 'اکتیس': 'iktees', 'بتیس': 'battees',
    'تینتیس': 'taintees', 'چونتیس': 'chauntees', 'پینتیس': 'paintees',
    'چھتیس': 'chhattees', 'سینتیس': 'saintees', 'اڑتیس': 'arhttees',
    'انتالیس': 'untaalees', 'چالیس': 'chalees', 'اکتالیس': 'iktaalees',
    'بیالیس': 'bayaalees', 'تینتالیس': 'taintaalees',
    'چوالیس': 'chavalees', 'پینتالیس': 'paintaalees',
    'چھیالیس': 'chhiyaalees', 'سینتالیس': 'saintaalees',
    'اڑتالیس': 'arhtaalees', 'انچاس': 'unchaas', 'پچاس': 'pachaas',
    'اکیاون': 'ikyavan', 'باون': 'bavan', 'ترپن': 'tirpan',
    'چون': 'chauvan', 'پچپن': 'pachpan', 'چھپن': 'chhappan',
    'ستاون': 'sattaavan', 'اٹھاون': 'athaavan', 'انسٹھ': 'unsath',
    'ساٹھ': 'saath', 'اکسٹھ': 'iksath', 'باسٹھ': 'basath',
    'ترسٹھ': 'tirsath', 'چونسٹھ': 'chaunsath', 'پینسٹھ': 'painsath',
    'چھیاسٹھ': 'chhiyaasath', 'سڑسٹھ': 'sarsath', 'اڑسٹھ': 'arhsath',
    'انہتر': 'unhattar', 'ستر': 'sattar', 'اکہتر': 'ikhattar',
    'بہتر': 'bahattar', 'تہتر': 'tihattar', 'چوہتر': 'chauhattar',
    'پچہتر': 'pachhattar', 'چھہتر': 'chhihattar', 'ستتر': 'sathattar',
    'اٹھہتر': 'athhattar', 'اناسی': 'unaasi', 'اسی': 'assi',
    'اکیاسی': 'ikyaasi', 'بیاسی': 'bayaasi', 'تراسی': 'tiraasi',
    'چوراسی': 'chauraasi', 'پچاسی': 'pachaasi', 'چھیاسی': 'chhiyaasi',
    'ستاسی': 'sattaasi', 'اٹھاسی': 'athaasi', 'نواسی': 'nawaasi',
    'نوے': 'nabbe', 'اکیانوے': 'ikyaanve', 'بانوے': 'baanve',
    'ترانوے': 'tiraanve', 'چورانوے': 'chauraanve', 'پچانوے': 'pachaanve',
    'چھیانوے': 'chhiyaanve', 'ستانوے': 'sattaanve', 'اٹھانوے': 'athaanve',
    'ننانوے': 'ninyaanve', 'سو': 'sau', 'ہزار': 'hazaar', 'لاکھ': 'lakh',
    'ڈیڑھ': 'dedh', 'ڈھائی': 'dhai', 'آدھا': 'aadha', 'آدھی': 'aadha',
    'ون': 'one', 'ٹو': 'two', 'تھری': 'three', 'فور': 'four',
    'فائیو': 'five', 'سکس': 'six', 'سیون': 'seven', 'ایٹ': 'eight',
    'نائن': 'nine', 'ٹین': 'ten', 'چیلر': 'chiller',
    'سیل': 'sale', 'کھاتا': 'khata', 'کھاتے': 'khata', 'دود': 'doodh',
    'لیا': 'liya', 'خریدا': 'khareeda', 'کھلایا': 'khilaya',
    'استعمال': 'istemal', 'منگوایا': 'mangwaya', 'بھیج': 'bheja',
    'ڈال': 'dala', 'نکال': 'nikala', 'بیچ': 'becha', 'ساڑھے': 'saadhe',
    'پونے': 'paune', 'سوا': 'sawa', 'پوائنٹ': 'point', 'نہیں': 'nahi',
    'پاؤ': 'pao', 'صفر': 'sifar', 'سپلائر': 'supplier',
    'کیش': 'cash', 'نقد': 'cash', 'جازکیش': 'jazzcash',
    'ایزی پیسہ': 'easypaisa', 'بینک': 'bank', 'بند': 'band',
    'درجہ': 'darja', 'حرارت': 'temperature', 'ٹمپریچر': 'temperature',
    'ڈگری': 'degree', 'صاف': 'saaf', 'صفائی': 'safai',
    'دھویا': 'dhoya', 'اصل': 'asal', 'گنا': 'gina', 'گنتی': 'ginti',
  };

  // ---------------------------------------------------------------------
  // Numbers: digits, Roman Urdu words, Urdu words (canonical ho chuke)
  // ---------------------------------------------------------------------

  static const _numberWords = <String, double>{
    'sifar': 0,
    'aik': 1,
    'ek': 1,
    'do': 2,
    'teen': 3,
    'char': 4,
    'paanch': 5,
    'panch': 5,
    'chhe': 6,
    'chay': 6,
    'saat': 7,
    'aath': 8,
    'nau': 9,
    'das': 10,
    'gyarah': 11,
    'barah': 12,
    'terah': 13,
    'chaudah': 14,
    'pandrah': 15,
    'solah': 16,
    'satrah': 17,
    'atharah': 18,
    'unnees': 19,
    'bees': 20,
    'ikkees': 21,
    'baees': 22,
    'teees': 23,
    'teis': 23,
    'chaubees': 24,
    'pachchees': 25,
    'chhabbees': 26,
    'sattaees': 27,
    'athaaees': 28,
    'untees': 29,
    'tees': 30,
    'iktees': 31,
    'battees': 32,
    'taintees': 33,
    'chauntees': 34,
    'paintees': 35,
    'chhattees': 36,
    'saintees': 37,
    'arhttees': 38,
    'untaalees': 39,
    'chalees': 40,
    'iktaalees': 41,
    'bayaalees': 42,
    'taintaalees': 43,
    'chavalees': 44,
    'paintaalees': 45,
    'chhiyaalees': 46,
    'saintaalees': 47,
    'arhtaalees': 48,
    'unchaas': 49,
    'pachaas': 50,
    'ikyavan': 51,
    'bavan': 52,
    'tirpan': 53,
    'chauvan': 54,
    'pachpan': 55,
    'chhappan': 56,
    'sattaavan': 57,
    'athaavan': 58,
    'unsath': 59,
    'saath': 60,
    'iksath': 61,
    'basath': 62,
    'tirsath': 63,
    'chaunsath': 64,
    'painsath': 65,
    'chhiyaasath': 66,
    'sarsath': 67,
    'arhsath': 68,
    'unhattar': 69,
    'sattar': 70,
    'ikhattar': 71,
    'bahattar': 72,
    'tihattar': 73,
    'chauhattar': 74,
    'pachhattar': 75,
    'chhihattar': 76,
    'sathattar': 77,
    'athhattar': 78,
    'unaasi': 79,
    'assi': 80,
    'ikyaasi': 81,
    'bayaasi': 82,
    'tiraasi': 83,
    'chauraasi': 84,
    'pachaasi': 85,
    'chhiyaasi': 86,
    'sattaasi': 87,
    'athaasi': 88,
    'nawaasi': 89,
    'nabbe': 90,
    'ikyaanve': 91,
    'baanve': 92,
    'tiraanve': 93,
    'chauraanve': 94,
    'pachaanve': 95,
    'chhiyaanve': 96,
    'sattaanve': 97,
    'athaanve': 98,
    'ninyaanve': 99,
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'fifteen': 15,
    'twenty': 20,
    'thirty': 30,
    'forty': 40,
    'fifty': 50,
    'sixty': 60,
    'seventy': 70,
    'eighty': 80,
    'ninety': 90,
    'dedh': 1.5,
    'dhai': 2.5,
    'aadha': 0.5,
    'aadhi': 0.5,
    'pao': 0.25,
  };

  static const _multipliers = <String, double>{
    'sau': 100,
    'hundred': 100,
    'thousand': 1000,
    'hazaar': 1000,
    'hazar': 1000,
    'lakh': 100000,
    'crore': 10000000,
    'karor': 10000000,
  };

  static bool _isNumberToken(String t) =>
      t == 'saadhe' ||
      t == 'paune' ||
      t == 'sawa' ||
      _numberWords.containsKey(t) ||
      _multipliers.containsKey(t) ||
      double.tryParse(t) != null;

  static List<_Span> _numberSpans(List<String> tokens) {
    final spans = <_Span>[];
    var i = 0;
    while (i < tokens.length) {
      if (!_isNumberToken(tokens[i])) {
        i++;
        continue;
      }
      final start = i;
      // "saadhe paanch" = 5.5, "paune paanch" = 4.75, "sawa paanch" = 5.25
      if ((tokens[i] == 'saadhe' ||
              tokens[i] == 'paune' ||
              tokens[i] == 'sawa') &&
          i + 1 < tokens.length &&
          _numberWords.containsKey(tokens[i + 1])) {
        final base = _numberWords[tokens[i + 1]]!;
        final add = tokens[i] == 'saadhe'
            ? 0.5
            : (tokens[i] == 'paune' ? -0.25 : 0.25);
        spans.add(_Span(start, i + 2, base + add));
        i += 2;
        continue;
      }
      // Digit token akela span hai ("180", "2.5"); us ke baad "point 5"
      // ho to fraction jod do.
      final digit = double.tryParse(tokens[i]);
      if (digit != null) {
        var value = digit;
        i++;
        if (i + 1 < tokens.length &&
            tokens[i] == 'point' &&
            _isNumberToken(tokens[i + 1])) {
          final frac = _wordValue(tokens[i + 1]);
          if (frac != null && frac < 100) {
            value += frac / (frac < 10 ? 10 : 100);
            i += 2;
          }
        }
        spans.add(_Span(start, i, value));
        continue;
      }
      // Number words ki lambi sequence: "aik sau assi", "paanch hazaar",
      // "do point paanch".
      var total = 0.0;
      var current = 0.0;
      var sawAny = false;
      while (i < tokens.length) {
        final t = tokens[i];
        if (t == 'point' &&
            sawAny &&
            i + 1 < tokens.length &&
            _isNumberToken(tokens[i + 1])) {
          final frac = _wordValue(tokens[i + 1]);
          if (frac != null && frac < 100) {
            current += frac / (frac < 10 ? 10 : 100);
            i += 2;
            break;
          }
          break;
        }
        final mult = _multipliers[t];
        if (mult != null) {
          if (mult == 100) {
            current = (current == 0 ? 1 : current) * 100;
          } else {
            total += (current == 0 ? 1 : current) * mult;
            current = 0;
          }
          sawAny = true;
          i++;
          continue;
        }
        final v = _numberWords[t];
        if (v == null) break;
        current += v;
        sawAny = true;
        i++;
      }
      if (sawAny) spans.add(_Span(start, i, total + current));
    }
    return spans;
  }

  static double? _wordValue(String t) => double.tryParse(t) ?? _numberWords[t];

  static bool _nextIs(List<String> tokens, _Span s, Set<String> ws) =>
      s.end < tokens.length && ws.contains(tokens[s.end]);

  // ---------------------------------------------------------------------
  // Customer fuzzy matching
  // ---------------------------------------------------------------------

  static const _stopwords = <String>{
    'farm',
    'chiller',
    'doodh',
    'dukaan',
    'shop',
    'khata',
    'dahi',
    'subah',
    'dopahar',
    'shaam',
    'raat',
    'kilo',
    'kg',
    'litre',
    'liter',
    'gram',
    'rupay',
    'rate',
    'farokht',
    'becha',
    'bechi',
    'bika',
    'dala',
    'dali',
    'nikala',
    'nikali',
    'nikla',
    'bheja',
    'bheji',
    'banai',
    'banaya',
    'jamai',
    'bani',
    'kharcha',
    'expense',
    'adaigi',
    'wasool',
    'mile',
    'mila',
    'diye',
    'diya',
    'di',
    'report',
    'hisab',
    'din',
    'pichle',
    'aaj',
    'kal',
    'parso',
    'bhains',
    'bhainson',
    'udhaar',
    'gahak',
    'customer',
    'paisay',
    'raqam',
    'mein',
    'se',
    'ko',
    'par',
    'ka',
    'ki',
    'ke',
    'ne',
    'aur',
    'number',
    'pehli',
    'doosri',
    'pehla',
    'doosra',
    'kharab',
    'zaya',
    'jama',
    'aaya',
    'gayi',
    'gaya',
    'hua',
    'hue',
    'karo',
    'banao',
    'dikhao',
    'batao',
    'hafta',
    'payment',
    'sale',
    'in',
    'out',
    'pohnchaya',
    'wastage',
    'point',
    'bhi',
    'hai',
    'tha',
    'thi',
    'kar',
    'do',
    'le',
    'liya',
    'dain',
    'dena',
    'supplier',
    'cash',
    'jazzcash',
    'easypaisa',
    'bank',
    'band',
    'close',
    'dayclose',
    'temperature',
    'temp',
    'degree',
    'darja',
    'saaf',
    'safai',
    'clean',
    'asal',
    'gina',
    'ginti',
    'dusri',
  };

  _Match _matchCustomer(
    List<String> tokens,
    List<AssistantCustomer> customers,
  ) {
    if (customers.isEmpty) return const _Match();
    // Command ke wo tokens jo naam ho sakte hain. Urdu script token ko
    // Roman mein bhi badal kar rakho taake Roman naam se match ho.
    final pool = <String>[];
    for (final t in tokens) {
      if (_stopwords.contains(t) || _isNumberToken(t)) continue;
      pool.add(t);
      final roman = _transliterate(t);
      if (roman != t && roman.isNotEmpty) pool.add(roman);
    }
    if (pool.isEmpty) return const _Match();

    final scored = <(AssistantCustomer, double)>[];
    for (final c in customers) {
      var best = 0.0;
      for (final name in [c.name, ...c.aliases]) {
        final nameTokens = _nameTokens(name).toList();
        if (nameTokens.isEmpty) continue;
        var sum = 0.0;
        var bestSingle = 0.0;
        var bestIsFirst = false;
        for (var i = 0; i < nameTokens.length; i++) {
          var tokenBest = 0.0;
          for (final p in pool) {
            final s = _tokenSimilarity(nameTokens[i], p);
            if (s > tokenBest) tokenBest = s;
          }
          sum += tokenBest;
          if (tokenBest > bestSingle) {
            bestSingle = tokenBest;
            bestIsFirst = i == 0;
          }
        }
        final avg = sum / nameTokens.length;
        // Sirf pehla naam bolna aam hai: "Ahmed ko 5 kilo".
        final single = bestSingle * (bestIsFirst ? 0.94 : 0.82);
        final score = avg > single ? avg : single;
        if (score > best) best = score;
      }
      if (best >= 0.6) scored.add((c, best));
    }
    if (scored.isEmpty) return const _Match();
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final candidates = scored
        .take(3)
        .map(
          (e) => AssistantCustomerCandidate(
            customerId: e.$1.id,
            name: e.$1.name,
            score: e.$2,
          ),
        )
        .toList();
    final top = scored.first;
    final ambiguous =
        scored.length > 1 && top.$2 - scored[1].$2 < 0.07 && top.$2 < 0.99;
    if (ambiguous) {
      return _Match(score: top.$2, candidates: candidates, ambiguous: true);
    }
    return _Match(customer: top.$1, score: top.$2, candidates: candidates);
  }

  /// Naam ke tokens, Urdu script ho to Roman transliteration bhi shamil.
  static Set<String> _nameTokens(String name) {
    final out = <String>{};
    for (final t in _tokenize(name)) {
      if (_stopwords.contains(t)) continue;
      out.add(t);
      final roman = _transliterate(t);
      if (roman.isNotEmpty) out.add(roman);
    }
    return out;
  }

  static double _tokenSimilarity(String a, String b) {
    if (a == b) return 1;
    if (a.length >= 3 && b.startsWith(a)) return 0.9;
    if (b.length >= 3 && a.startsWith(b)) return 0.9;
    final lev = _levenshtein(a, b);
    final maxLen = a.length > b.length ? a.length : b.length;
    var score = 1 - lev / maxLen;
    // Vowels hata kar consonant skeleton: "ahmd" ~ "ahmed",
    // "mhmd" (محمد) ~ "muhammad".
    final sa = a.replaceAll(RegExp('[aeiou]'), '');
    final sb = b.replaceAll(RegExp('[aeiou]'), '');
    if (sa.isNotEmpty && sb.isNotEmpty) {
      final sLev = _levenshtein(sa, sb);
      final sMax = sa.length > sb.length ? sa.length : sb.length;
      final skeleton = (1 - sLev / sMax) * 0.96;
      if (skeleton > score) score = skeleton;
    }
    return score;
  }

  static int _levenshtein(String a, String b) {
    final m = a.length;
    final n = b.length;
    if (m == 0) return n;
    if (n == 0) return m;
    var prev = List<int>.generate(n + 1, (j) => j);
    for (var i = 1; i <= m; i++) {
      final cur = List<int>.filled(n + 1, 0)..[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = [
          prev[j] + 1,
          cur[j - 1] + 1,
          prev[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[n];
  }

  /// Urdu script ki rough Roman transliteration, sirf matching ke liye.
  static String _transliterate(String t) {
    if (!RegExp(r'[\u0600-\u06FF]').hasMatch(t)) return t;
    const map = <String, String>{
      'ا': 'a',
      'آ': 'aa',
      'ب': 'b',
      'پ': 'p',
      'ت': 't',
      'ٹ': 't',
      'ث': 's',
      'ج': 'j',
      'چ': 'ch',
      'ح': 'h',
      'خ': 'kh',
      'د': 'd',
      'ڈ': 'd',
      'ذ': 'z',
      'ر': 'r',
      'ڑ': 'r',
      'ز': 'z',
      'ژ': 'zh',
      'س': 's',
      'ش': 'sh',
      'ص': 's',
      'ض': 'z',
      'ط': 't',
      'ظ': 'z',
      'ع': 'a',
      'غ': 'gh',
      'ف': 'f',
      'ق': 'q',
      'ک': 'k',
      'گ': 'g',
      'ل': 'l',
      'م': 'm',
      'ن': 'n',
      'ں': 'n',
      'و': 'o',
      'ہ': 'h',
      'ھ': 'h',
      'ی': 'i',
      'ے': 'e',
      'ئ': 'i',
      'ء': '',
    };
    final buf = StringBuffer();
    for (final ch in t.split('')) {
      buf.write(map[ch] ?? ch);
    }
    return buf.toString();
  }
}

class _Span {
  _Span(this.start, this.end, this.value);

  final int start;

  /// Exclusive.
  final int end;
  final double value;
  bool used = false;
}

class _Match {
  const _Match({
    this.customer,
    this.score = 0,
    this.candidates = const [],
    this.ambiguous = false,
  });

  final AssistantCustomer? customer;
  final double score;
  final List<AssistantCustomerCandidate> candidates;
  final bool ambiguous;
}
