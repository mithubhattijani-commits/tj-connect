import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'drive_sync.dart';
import 'report.dart';
import 'store.dart';
import 'update.dart';

// Logo colors: gehra sabz + sunehra. Saaf safed cards, gehra readable text
// (Magic Box / Newspaper ki tarah professional light UI, cartoonish nahi).
const kGreen = Color(0xFF0B3D22);
const kGreenDeep = Color(0xFF062B17);
const kGold = Color(0xFFC9A227);
const kGoldSoft = Color(0xFFF3E9C8);
const kBg = Color(0xFFF6F4EC);
const kInk = Color(0xFF17211A);
const kMuted = Color(0xFF5B6B5F);
const kBorder = Color(0xFFE3DFCE);

String fmtKg(double v) =>
    '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1)} kg';
String fmtRs(double v) => 'Rs ${v.toStringAsFixed(0)}';

int _idSeq = 0;
String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_idSeq++}';

/// "12,5" bhi chale; khaali/ghalat par null.
double? parseNum(String t) => double.tryParse(t.trim().replaceAll(',', '.'));

/// 0309... -> 92309...; sirf digits rakhta hai.
String normalizePhone(String n) {
  var d = n.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('0')) d = '92${d.substring(1)}';
  return d;
}

/// 923085270907 -> 0308 5270907 (button par saaf dikhane ke liye).
String displayPhone(String n) {
  final d = normalizePhone(n);
  if (d.length == 12 && d.startsWith('92')) {
    return '0${d.substring(2, 5)} ${d.substring(5)}';
  }
  return n;
}

Widget logoCircle(double size) => Container(
  padding: const EdgeInsets.all(2),
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    border: Border.all(color: kGold, width: 2),
  ),
  child: ClipOval(
    child: Image.asset(
      'assets/logo.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
    ),
  ),
);

Widget sectionTitle(String t) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
  child: Row(
    children: [
      Container(width: 4, height: 18, color: kGold),
      const SizedBox(width: 8),
      Text(
        t,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: kGreen,
        ),
      ),
    ],
  ),
);

/// Aaya / Sale / Bacha jaisi 3 values ek saaf row mein.
Widget metricRow(List<(String, String)> items) => Row(
  children: [
    for (final (label, value) in items)
      Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: kBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kBorder),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: kGreen,
                ),
              ),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontSize: 12, color: kMuted)),
            ],
          ),
        ),
      ),
  ],
);

void main() => runApp(const DairyApp());

class DairyApp extends StatefulWidget {
  const DairyApp({super.key});
  @override
  State<DairyApp> createState() => _DairyAppState();
}

class _DairyAppState extends State<DairyApp> {
  final store = DairyStore();
  bool splash = true;

  @override
  void initState() {
    super.initState();
    store.load();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => splash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mughal Dairy Milk',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.light(
          primary: kGreen,
          onPrimary: Colors.white,
          secondary: kGold,
          surface: Colors.white,
          onSurface: kInk,
        ),
        scaffoldBackgroundColor: kBg,
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: kInk, fontSize: 16),
          bodyMedium: TextStyle(color: kInk, fontSize: 14),
          titleMedium: TextStyle(color: kInk, fontWeight: FontWeight.w700),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kGreenDeep,
          foregroundColor: Colors.white,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 1,
          shadowColor: const Color(0x1A0B3D22),
          margin: const EdgeInsets.symmetric(vertical: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: kBorder),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: kGreen,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 50),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: kGreen),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          labelStyle: const TextStyle(color: kMuted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kGreen, width: 1.6),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white,
          selectedColor: kGoldSoft,
          side: const BorderSide(color: kBorder),
          labelStyle: const TextStyle(color: kInk, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: SegmentedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: kInk,
            selectedBackgroundColor: kGreen,
            selectedForegroundColor: Colors.white,
            side: const BorderSide(color: kBorder),
          ),
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
          titleTextStyle: TextStyle(
            color: kGreen,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: kGoldSoft,
          elevation: 3,
          labelTextStyle: WidgetStatePropertyAll(
            TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: kGreenDeep,
          contentTextStyle: TextStyle(color: Colors.white),
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: splash
          ? const SplashScreen()
          : AnimatedBuilder(
              animation: store,
              builder: (_, _) => store.loaded
                  ? HomeShell(store: store)
                  : const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    ),
            ),
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kGreen, kGreenDeep],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            logoCircle(220),
            const SizedBox(height: 24),
            const Text(
              'Mughal Dairy Milk',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            Container(width: 56, height: 3, color: kGold),
            const SizedBox(height: 10),
            const Text(
              'Farm  •  Chiller  •  Shops  •  Khata',
              style: TextStyle(color: kGoldSoft, fontSize: 14),
            ),
          ],
        ),
      ),
    ),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store});
  final DairyStore store;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  DateTime date = DateTime.now();
  String get d => dateKey(date);
  DairyStore get s => widget.store;

  @override
  void initState() {
    super.initState();
    s.addListener(_driveAutoSave);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) UpdateService.checkAndShow(context);
      DriveSync.schedule(s);
    });
  }

  void _driveAutoSave() => DriveSync.schedule(s);

  @override
  void dispose() {
    s.removeListener(_driveAutoSave);
    super.dispose();
  }

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardTab(store: s, date: d),
      FarmTab(store: s, date: d),
      ShopsTab(store: s, date: d),
      KhataTab(store: s, date: d),
      ReportTab(store: s, date: d),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            logoCircle(34),
            const SizedBox(width: 10),
            const Flexible(child: Text('Mughal Dairy Milk')),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: pickDate,
            icon: const Icon(Icons.calendar_month, color: kGold),
            label: Text(d, style: const TextStyle(color: Colors.white)),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => showSettings(context, s),
          ),
        ],
      ),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.agriculture), label: 'Farm'),
          NavigationDestination(icon: Icon(Icons.store), label: 'Shops'),
          NavigationDestination(icon: Icon(Icons.book), label: 'Khata'),
          NavigationDestination(icon: Icon(Icons.summarize), label: 'Report'),
        ],
      ),
    );
  }
}

Future<void> openWhatsApp(String number, [String text = '']) async {
  final clean = normalizePhone(number);
  if (clean.length < 10) return;
  final uri = Uri.parse(
    'https://wa.me/$clean${text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}'}',
  );
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // WhatsApp/browser na khule to app crash na ho.
  }
}

Future<void> exportDriveBackup(BuildContext context, DairyStore s) async {
  try {
    final dir = await getTemporaryDirectory();
    final stamp = dateKey(DateTime.now());
    final file = File('${dir.path}/mughal-dairy-backup-$stamp.json');
    await file.writeAsString(s.exportBackupJson());
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: 'Mughal Dairy Milk backup $stamp',
        text: 'Google Drive mein save karein: Mughal Dairy Milk saara record backup',
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup export nahi ho saka')),
      );
    }
  }
}

Future<void> restoreDriveBackup(BuildContext context, DairyStore s) async {
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (file == null) return;
    if (file.path == null) return;
    final raw = await File(file.path!).readAsString();
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup restore karein?'),
        content: const Text(
          'Maujooda saara record backup file wale record se badal jayega.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final restored = s.importBackupJson(raw);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          restored ? 'Backup restore ho gaya' : 'Ye sahi backup file nahi hai',
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup restore nahi ho saka')),
      );
    }
  }
}

void showSettings(BuildContext context, DairyStore s) {
  final numCtl = TextEditingController(text: s.whatsappNumber);
  final reportNumCtl = TextEditingController(text: s.reportWhatsappNumber);
  final rateCtl = TextEditingController(text: s.defaultRate.toStringAsFixed(0));
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Settings'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: numCtl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'WhatsApp rabta number 1 (923...)',
            ),
          ),
          TextField(
            controller: reportNumCtl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Daily report WhatsApp number (923...)',
            ),
          ),
          TextField(
            controller: rateCtl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Default rate Rs/kg'),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              final ok = await DriveSync.connectAndSync(s);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'Google Drive auto-save on ho gaya'
                          : 'Google Drive connect nahi ho saka',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.cloud_sync),
            label: const Text('Google Drive auto-save on karein'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              await exportDriveBackup(context, s);
            },
            icon: const Icon(Icons.cloud_upload),
            label: const Text('Google Drive backup export'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              await restoreDriveBackup(context, s);
            },
            icon: const Icon(Icons.cloud_download),
            label: const Text('Google Drive se restore'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              UpdateService.checkAndShow(context, manual: true);
            },
            icon: const Icon(Icons.system_update),
            label: const Text('Check for updates'),
          ),
          const SizedBox(height: 6),
          const Text(
            'Version $kAppVersionName',
            style: TextStyle(color: kMuted, fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final num = normalizePhone(numCtl.text);
            final reportNum = normalizePhone(reportNumCtl.text);
            final rate = parseNum(rateCtl.text);
            if (num.length < 10 ||
                reportNum.length < 10 ||
                rate == null ||
                rate <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Sahi WhatsApp number aur rate likhein'),
                ),
              );
              return;
            }
            s.setWhatsapp(num);
            s.setReportWhatsapp(reportNum);
            s.setDefaultRate(rate);
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

Widget statCard(String title, String value, IconData icon) => Card(
  child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: kGoldSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: kGreen, size: 20),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: kGreen,
          ),
        ),
        const SizedBox(height: 2),
        Text(title, style: const TextStyle(color: kMuted, fontSize: 13)),
      ],
    ),
  ),
);

class DashboardTab extends StatelessWidget {
  const DashboardTab({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;

  @override
  Widget build(BuildContext context) {
    final s = store;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [kGreen, kGreenDeep],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kGold.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: [
              logoCircle(76),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mughal Dairy Milk',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Date: $date',
                      style: const TextStyle(color: kGoldSoft),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cash wasool: ${fmtRs(s.totalCashReceived(date))}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        sectionTitle('Aaj ka khulasa'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.45,
          mainAxisSpacing: 4,
          crossAxisSpacing: 8,
          children: [
            statCard('Farm doodh aaj', fmtKg(s.farmTotal(date)), Icons.pets),
            statCard(
              'Chiller balance',
              fmtKg(s.chillerBalance(date)),
              Icons.ac_unit,
            ),
            statCard(
              'Shop 1 bacha',
              fmtKg(s.shopRemaining(date, 1)),
              Icons.store,
            ),
            statCard(
              'Shop 2 bacha',
              fmtKg(s.shopRemaining(date, 2)),
              Icons.storefront,
            ),
            statCard(
              'Cash wasool aaj',
              fmtRs(s.totalCashReceived(date)),
              Icons.payments,
            ),
            statCard(
              'Khata udhaar aaj',
              fmtRs(s.khataSaleAmount(date)),
              Icons.book,
            ),
            statCard(
              'Total baqaya',
              fmtRs(s.totalDues(date)),
              Icons.account_balance_wallet,
            ),
            statCard(
              'Dahi bachi',
              fmtKg(s.dahiRemaining(date)),
              Icons.icecream,
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF25D366),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          onPressed: () => openWhatsApp(
            s.whatsappNumber,
            'Assalam o Alaikum, Mughal Dairy Milk',
          ),
          icon: const Icon(Icons.chat),
          label: Text(
            'WhatsApp ${displayPhone(s.whatsappNumber)}',
            style: const TextStyle(fontSize: 17),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: kGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          onPressed: () => openWhatsApp(
            s.reportWhatsappNumber,
            'Assalam o Alaikum, Mughal Dairy Milk',
          ),
          icon: const Icon(Icons.chat),
          label: Text(
            'WhatsApp report number ${displayPhone(s.reportWhatsappNumber)}',
            style: const TextStyle(fontSize: 17),
          ),
        ),
      ],
    );
  }
}

// ---------------- Entry dialog ----------------

Future<void> showEntryDialog(
  BuildContext context,
  DairyStore s,
  String date, {
  required String type,
  required String title,
  int? shop,
  String? customerId,
  bool askRate = false,
  bool askAmount = false,
  bool askSession = false,
  bool askDest = false,
  bool askMilkUsed = false,
  String qtyLabel = 'Quantity (kg)',
}) async {
  final qtyCtl = TextEditingController();
  final rateCtl = TextEditingController(
    text:
        (customerId != null
                ? (s.customerById(customerId)?.rate ?? s.defaultRate)
                : s.defaultRate)
            .toStringAsFixed(0),
  );
  final amountCtl = TextEditingController();
  final milkCtl = TextEditingController();
  final noteCtl = TextEditingController();
  String session = 'subah';
  String dest = 'shop1';
  String? error;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) {
        final qty = parseNum(qtyCtl.text) ?? 0;
        final rate = parseNum(rateCtl.text) ?? 0;
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (askSession)
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'subah', label: Text('Subah')),
                      ButtonSegment(value: 'dopahar', label: Text('Dopahar')),
                      ButtonSegment(value: 'shaam', label: Text('Shaam')),
                    ],
                    selected: {session},
                    onSelectionChanged: (v) => setSt(() => session = v.first),
                  ),
                if (askDest)
                  DropdownButtonFormField<String>(
                    initialValue: dest,
                    decoration: const InputDecoration(labelText: 'Kahan gaya'),
                    items: const [
                      DropdownMenuItem(value: 'shop1', child: Text('Shop 1')),
                      DropdownMenuItem(value: 'shop2', child: Text('Shop 2')),
                      DropdownMenuItem(value: 'khata', child: Text('Khata')),
                      DropdownMenuItem(value: 'dahi', child: Text('Dahi')),
                      DropdownMenuItem(
                        value: 'wastage',
                        child: Text('Wastage'),
                      ),
                    ],
                    onChanged: (v) => setSt(() => dest = v ?? 'shop1'),
                  ),
                if (!askAmount)
                  TextField(
                    controller: qtyCtl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(labelText: qtyLabel),
                    onChanged: (_) => setSt(() {}),
                  ),
                if (askMilkUsed)
                  TextField(
                    controller: milkCtl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Doodh kitna laga (kg)',
                    ),
                  ),
                if (askRate) ...[
                  TextField(
                    controller: rateCtl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Rate Rs/kg'),
                    onChanged: (_) => setSt(() {}),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final r in [165, 170, 180, 200])
                        ChoiceChip(
                          label: Text('$r'),
                          selected: rate == r.toDouble(),
                          onSelected: (_) => setSt(() => rateCtl.text = '$r'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: kGoldSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Total: ${fmtRs(qty * rate)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: kGreen,
                      ),
                    ),
                  ),
                ],
                if (askAmount)
                  TextField(
                    controller: amountCtl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Raqam Rs'),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtl,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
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
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final amount = parseNum(amountCtl.text) ?? 0;
                final milk = parseNum(milkCtl.text) ?? 0;
                // Khaali / zero / negative entry totals kharab karti hai.
                final bad = askAmount
                    ? amount <= 0
                    : qty <= 0 || (askRate && rate <= 0) || milk < 0;
                if (bad) {
                  setSt(
                    () => error = askAmount
                        ? 'Sahi raqam likhein'
                        : 'Sahi quantity${askRate ? ' aur rate' : ''} likhein',
                  );
                  return;
                }
                s.addEntry(
                  DairyEntry(
                    id: newId(),
                    date: date,
                    type: type,
                    qty: askAmount ? 0 : qty,
                    rate: askRate ? rate : 0,
                    amount: askAmount ? amount : 0,
                    shop: shop,
                    customerId: customerId,
                    dest: askDest ? dest : null,
                    session: askSession ? session : null,
                    milkUsed: milk,
                    note: noteCtl.text.trim(),
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    ),
  );
}

String entryTitle(DairyStore s, DairyEntry e) {
  switch (e.type) {
    case EType.farm:
      return 'Farm doodh (${e.session ?? ''})';
    case EType.chillerIn:
      return 'Chiller IN (${e.session ?? 'waqt nahi'})';
    case EType.chillerOut:
      return 'Chiller OUT (${e.session ?? 'waqt nahi'}) → ${e.dest}';
    case EType.shopSale:
      return 'Shop ${e.shop} sale @ ${e.rate.toStringAsFixed(0)}';
    case EType.khataSale:
      return 'Khata: ${s.customerById(e.customerId)?.name ?? ''} @ ${e.rate.toStringAsFixed(0)}';
    case EType.dahiMade:
      return 'Dahi bani (doodh ${fmtKg(e.milkUsed)})';
    case EType.dahiSale:
      return e.shop != null
          ? 'Shop ${e.shop} dahi sale @ ${e.rate.toStringAsFixed(0)}'
          : 'Khata dahi: ${s.customerById(e.customerId)?.name ?? ''}';
    case EType.payment:
      return 'Payment: ${s.customerById(e.customerId)?.name ?? ''}';
    case EType.wastage:
      return 'Wastage ${e.shop != null ? 'Shop ${e.shop}' : ''}';
    case EType.expense:
      return 'Kharcha ${e.note}';
    default:
      return e.type;
  }
}

Widget entryList(DairyStore s, List<DairyEntry> list) {
  if (list.isEmpty) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Text('Aaj koi entry nahi'),
    );
  }
  return Column(
    children: [
      for (final e in list.reversed)
        Card(
          child: ListTile(
            title: Text(entryTitle(s, e)),
            subtitle: e.note.isEmpty ? null : Text(e.note),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  e.type == EType.payment || e.type == EType.expense
                      ? fmtRs(e.total)
                      : '${fmtKg(e.qty)}${e.rate > 0 ? ' • ${fmtRs(e.total)}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => s.deleteEntry(e.id),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

Widget bigButton(String label, IconData icon, VoidCallback onTap) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      label: Text(label),
    ),
  ),
);

// ---------------- Farm / Chiller tab ----------------

class FarmTab extends StatelessWidget {
  const FarmTab({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;

  @override
  Widget build(BuildContext context) {
    final s = store;
    final list = s
        .onDate(date)
        .where(
          (e) =>
              e.type == EType.farm ||
              e.type == EType.chillerIn ||
              e.type == EType.chillerOut,
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.7,
          children: [
            statCard('Farm doodh', fmtKg(s.farmTotal(date)), Icons.pets),
            statCard(
              'Chiller balance',
              fmtKg(s.chillerBalance(date)),
              Icons.ac_unit,
            ),
            statCard('Chiller IN aaj', fmtKg(s.chillerIn(date)), Icons.login),
            statCard(
              'Chiller OUT aaj',
              fmtKg(s.chillerOut(date)),
              Icons.logout,
            ),
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chiller teen waqt',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: kGreen,
                  ),
                ),
                const SizedBox(height: 8),
                metricRow([
                  ('IN Subah', fmtKg(s.chillerInSession(date, 'subah'))),
                  ('IN Dopahar', fmtKg(s.chillerInSession(date, 'dopahar'))),
                  ('IN Shaam', fmtKg(s.chillerInSession(date, 'shaam'))),
                ]),
                const SizedBox(height: 6),
                metricRow([
                  ('OUT Subah', fmtKg(s.chillerOutSession(date, 'subah'))),
                  ('OUT Dopahar', fmtKg(s.chillerOutSession(date, 'dopahar'))),
                  ('OUT Shaam', fmtKg(s.chillerOutSession(date, 'shaam'))),
                ]),
              ],
            ),
          ),
        ),
        bigButton(
          'Farm doodh add',
          Icons.pets,
          () => showEntryDialog(
            context,
            s,
            date,
            type: EType.farm,
            title: 'Farm doodh',
            askSession: true,
          ),
        ),
        bigButton(
          'Chiller IN',
          Icons.login,
          () => showEntryDialog(
            context,
            s,
            date,
            type: EType.chillerIn,
            title: 'Chiller mein gaya',
            askSession: true,
          ),
        ),
        bigButton(
          'Chiller OUT',
          Icons.logout,
          () => showEntryDialog(
            context,
            s,
            date,
            type: EType.chillerOut,
            title: 'Chiller se nikla',
            askSession: true,
            askDest: true,
          ),
        ),
        const SizedBox(height: 8),
        entryList(s, list),
      ],
    );
  }
}

// ---------------- Shops tab ----------------

class ShopsTab extends StatelessWidget {
  const ShopsTab({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;

  Widget shopSection(BuildContext context, int shop) {
    final s = store;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.storefront, color: kGold),
                const SizedBox(width: 8),
                Text(
                  'Shop $shop',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: kGreen,
                  ),
                ),
                const Spacer(),
                Text(
                  fmtRs(s.shopSaleAmount(date, shop)),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            metricRow([
              ('Aaj aaya', fmtKg(s.shopReceived(date, shop))),
              ('Sale', fmtKg(s.shopSoldQty(date, shop))),
              ('Bacha', fmtKg(s.shopRemaining(date, shop))),
            ]),
            const SizedBox(height: 6),
            bigButton(
              'Shop $shop doodh sale',
              Icons.sell,
              () => showEntryDialog(
                context,
                s,
                date,
                type: EType.shopSale,
                title: 'Shop $shop sale',
                shop: shop,
                askRate: true,
              ),
            ),
            bigButton(
              'Shop $shop dahi sale',
              Icons.icecream,
              () => showEntryDialog(
                context,
                s,
                date,
                type: EType.dahiSale,
                title: 'Shop $shop dahi sale',
                shop: shop,
                askRate: true,
                qtyLabel: 'Dahi quantity (kg)',
              ),
            ),
            bigButton(
              'Shop $shop wastage',
              Icons.delete,
              () => showEntryDialog(
                context,
                s,
                date,
                type: EType.wastage,
                title: 'Shop $shop wastage',
                shop: shop,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = store;
    final list = s
        .onDate(date)
        .where(
          (e) =>
              e.type == EType.shopSale ||
              e.type == EType.dahiSale ||
              e.type == EType.dahiMade ||
              e.type == EType.wastage ||
              e.type == EType.expense,
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        shopSection(context, 1),
        shopSection(context, 2),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.icecream, color: kGold),
                    SizedBox(width: 8),
                    Text(
                      'Dahi',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: kGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                metricRow([
                  ('Aaj bani', fmtKg(s.dahiMade(date))),
                  ('Biki', fmtKg(s.dahiSoldQty(date))),
                  ('Bachi', fmtKg(s.dahiRemaining(date))),
                ]),
                const SizedBox(height: 6),
                bigButton(
                  'Dahi bani add',
                  Icons.icecream,
                  () => showEntryDialog(
                    context,
                    s,
                    date,
                    type: EType.dahiMade,
                    title: 'Dahi bani',
                    askMilkUsed: true,
                    qtyLabel: 'Dahi kitni bani (kg)',
                  ),
                ),
                bigButton(
                  'Kharcha add',
                  Icons.money_off,
                  () => showEntryDialog(
                    context,
                    s,
                    date,
                    type: EType.expense,
                    title: 'Kharcha',
                    askAmount: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        entryList(s, list),
      ],
    );
  }
}

// ---------------- Khata tab ----------------

class KhataTab extends StatelessWidget {
  const KhataTab({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;

  void addCustomer(BuildContext context) {
    final nameCtl = TextEditingController();
    final phoneCtl = TextEditingController();
    final rateCtl = TextEditingController(
      text: store.defaultRate.toStringAsFixed(0),
    );
    final balCtl = TextEditingController(text: '0');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Naya customer'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtl,
                decoration: const InputDecoration(labelText: 'Naam'),
              ),
              TextField(
                controller: phoneCtl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile / WhatsApp',
                ),
              ),
              TextField(
                controller: rateCtl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Rate Rs/kg'),
              ),
              TextField(
                controller: balCtl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pichla baqaya Rs',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final rate = parseNum(rateCtl.text);
              if (nameCtl.text.trim().isEmpty || rate == null || rate <= 0) {
                return;
              }
              store.addCustomer(
                Customer(
                  id: newId(),
                  name: nameCtl.text.trim(),
                  phone: phoneCtl.text.trim(),
                  rate: rate,
                  openingBalance: parseNum(balCtl.text) ?? 0,
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = store;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [kGreen, kGreenDeep]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.account_balance_wallet, color: kGold),
              const SizedBox(width: 10),
              const Text(
                'Total baqaya',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              const Spacer(),
              Text(
                fmtRs(s.totalDues(date)),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        bigButton(
          'Naya customer add',
          Icons.person_add,
          () => addCustomer(context),
        ),
        const SizedBox(height: 8),
        if (s.customers.isEmpty)
          const Text('Abhi koi customer nahi. Naya customer add karein.'),
        for (final c in s.customers)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: kGoldSoft,
                child: Text(
                  c.name.characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: kGreen,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              title: Text(
                c.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('Rate ${c.rate.toStringAsFixed(0)} • ${c.phone}'),
              trailing: Text(
                fmtRs(s.customerBalance(c.id, date)),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      CustomerPage(store: s, customer: c, date: date),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class CustomerPage extends StatelessWidget {
  const CustomerPage({
    super.key,
    required this.store,
    required this.customer,
    required this.date,
  });
  final DairyStore store;
  final Customer customer;
  final String date;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, _) {
        final s = store;
        final list =
            s.entries.where((e) => e.customerId == customer.id).toList()
              ..sort((a, b) => b.date.compareTo(a.date));
        return Scaffold(
          appBar: AppBar(title: Text(customer.name)),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(
                'Baqaya: ${fmtRs(s.customerBalance(customer.id, date))}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              bigButton(
                'Doodh diya (khata)',
                Icons.local_drink,
                () => showEntryDialog(
                  context,
                  s,
                  date,
                  type: EType.khataSale,
                  title: '${customer.name} ko doodh',
                  customerId: customer.id,
                  askRate: true,
                  askSession: true,
                ),
              ),
              bigButton(
                'Dahi di (khata)',
                Icons.icecream,
                () => showEntryDialog(
                  context,
                  s,
                  date,
                  type: EType.dahiSale,
                  title: '${customer.name} ko dahi',
                  customerId: customer.id,
                  askRate: true,
                  qtyLabel: 'Dahi quantity (kg)',
                ),
              ),
              bigButton(
                'Payment wasool',
                Icons.payments,
                () => showEntryDialog(
                  context,
                  s,
                  date,
                  type: EType.payment,
                  title: '${customer.name} payment',
                  customerId: customer.id,
                  askAmount: true,
                ),
              ),
              if (customer.phone.isNotEmpty)
                bigButton('WhatsApp bill bhejein', Icons.chat, () {
                  final bill =
                      'Mughal Dairy Milk\n'
                      'Customer: ${customer.name}\n'
                      'Date: $date\n'
                      'Baqaya: ${fmtRs(s.customerBalance(customer.id, date))}';
                  openWhatsApp(customer.phone, bill);
                }),
              const SizedBox(height: 8),
              for (final e in list)
                Card(
                  child: ListTile(
                    title: Text('${e.date} • ${entryTitle(s, e)}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          e.type == EType.payment
                              ? '- ${fmtRs(e.total)}'
                              : '${fmtKg(e.qty)} • ${fmtRs(e.total)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => s.deleteEntry(e.id),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------- Report tab ----------------

class ReportTab extends StatefulWidget {
  const ReportTab({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;
  @override
  State<ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<ReportTab> {
  final boundaryKey = GlobalKey();

  Future<File?> makeJpgFile() async {
    final ctx = boundaryKey.currentContext;
    if (ctx == null) return null;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.5);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;
    final decoded = img.decodePng(byteData.buffer.asUint8List());
    if (decoded == null) return null;
    final jpg = img.encodeJpg(decoded, quality: 92);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/mughal-dairy-report-${widget.date}.jpg');
    await file.writeAsBytes(jpg);
    return file;
  }

  void jpgError() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('JPG nahi ban saka, text report bhejein')),
      );
    }
  }

  Future<void> shareJpg() async {
    try {
      final file = await makeJpgFile();
      if (file == null) return jpgError();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/jpeg')],
          text: 'Mughal Dairy Milk daily report ${widget.date}',
        ),
      );
    } catch (_) {
      jpgError();
    }
  }

  /// Ek click: JPG seedha report number ki WhatsApp chat mein attach ho jaye.
  Future<void> sendJpgWhatsApp() async {
    try {
      final file = await makeJpgFile();
      if (file == null) return jpgError();
      const channel = MethodChannel('mughal_dairy/whatsapp');
      final ok = await channel.invokeMethod<bool>('sendImage', {
        'path': file.path,
        'number': normalizePhone(widget.store.reportWhatsappNumber),
        'caption': 'Mughal Dairy Milk daily report ${widget.date}',
      });
      if (ok != true) {
        // WhatsApp na mile to aam share khul jaye, report rukay nahi.
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'image/jpeg')],
            text: 'Mughal Dairy Milk daily report ${widget.date}',
          ),
        );
      }
    } catch (_) {
      jpgError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = buildDailyReport(widget.store, widget.date);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        RepaintBoundary(
          key: boundaryKey,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kGold, width: 1.4),
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                logoCircle(88),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: kInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        bigButton(
          'Daily report text WhatsApp '
          '${displayPhone(widget.store.reportWhatsappNumber)} par bhejein',
          Icons.chat,
          () => openWhatsApp(widget.store.reportWhatsappNumber, text),
        ),
        bigButton(
          'Daily report JPG WhatsApp '
          '${displayPhone(widget.store.reportWhatsappNumber)} par bhejein',
          Icons.image,
          () => sendJpgWhatsApp(),
        ),
        bigButton('Report JPG share karein', Icons.share, () => shareJpg()),
        bigButton(
          'Report text share karein',
          Icons.share,
          () => SharePlus.instance.share(ShareParams(text: text)),
        ),
        bigButton('Report copy karein', Icons.copy, () async {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Report copy ho gayi')),
            );
          }
        }),
      ],
    );
  }
}
