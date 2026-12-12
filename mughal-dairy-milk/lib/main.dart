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
import 'package:record/record.dart';

import 'assistant_parser.dart';
import 'assistant_ui.dart';
import 'date_field.dart';
import 'motion.dart';
import 'drive_sync.dart';
import 'voice_service.dart';
import 'report.dart';
import 'store.dart';
import 'sync.dart';
import 'update.dart';
import 'wanda_tab.dart';
import 'staff_tab.dart';
import 'home_features.dart';
import 'khata_features.dart';
import 'extra_features.dart';
import 'export_features.dart';

import 'dart:async';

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
          fontWeight: FontWeight.w800,
          color: kGreen,
        ),
      ),
    ],
  ),
);

/// Aaya / Sale / Bacha jaisi 3 values ek saaf row mein.
Widget metricRow(List<(String, String)> items, {List<VoidCallback?>? onTaps}) =>
    Row(
      children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: MotionIn(
              index: i,
              child: InkWell(
                onTap: onTaps != null && i < onTaps.length ? onTaps[i] : null,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: kBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kBorder),
                  ),
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedValue(
                          items[i].$2,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: kGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                    ],
                  ),
                ),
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
    store.load().then((_) {
      DairySync.start(store);
      DriveSync.startMidnightSchedule(store);
    });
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
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: ZoomPageTransitionsBuilder(),
            TargetPlatform.iOS: ZoomPageTransitionsBuilder(),
          },
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(
            color: kInk,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          bodyMedium: TextStyle(
            color: kInk,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          titleMedium: TextStyle(color: kInk, fontWeight: FontWeight.w800),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kGreenDeep,
          foregroundColor: Colors.white,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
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
              fontWeight: FontWeight.w800,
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
            fontWeight: FontWeight.w900,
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
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: splash
            ? const SplashScreen(key: ValueKey('splash'))
            : AnimatedBuilder(
                animation: store,
                builder: (_, _) => store.loaded
                    ? HomeShell(store: store)
                    : const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      ),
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
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.82, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: logoCircle(220),
            ),
            const SizedBox(height: 24),
            const Text(
              'Mughal Dairy Milk',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            Container(width: 56, height: 3, color: kGold),
            const SizedBox(height: 10),
            const Text(
              'Farm  •  Chiller  •  Shop  •  Khata',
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

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int tab = 0;
  final assistant = AssistantUiController();
  final recorder = AudioRecorder();
  String? recordingPath;
  AssistantCommand? pendingCommand;
  DateTime date = DateTime.now();
  String get d => dateKey(date);
  DairyStore get s => widget.store;

  Timer? _midnightTimer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
    s.addListener(_driveAutoSave);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      s.ensureChillerCycleStart(d);
      if (s.chillerClearDue(d)) {
        await showChillerAlert(context, s, d);
      }
      if (mounted) UpdateService.checkAndShow(context);
      DriveSync.schedule(s);
      if (VoiceService.supported) {
        // Urdu voice model background download-once.
        VoiceService.ensureModel().then((_) {}, onError: (_) {});
      }
    });
  }

  void _driveAutoSave() => DriveSync.schedule(s);

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    _midnightTimer = Timer(next.difference(now), () {
      if (!mounted) return;
      setState(() => date = DateTime.now());
      DairySync.onAppResumed();
      DriveSync.onAppResumed(s);
      _scheduleMidnight();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final today = DateTime.now();
      if (dateKey(date) != dateKey(today) &&
          date.difference(today).inDays.abs() <= 1) {
        setState(() => date = today);
      }
      DairySync.onAppResumed();
      DriveSync.onAppResumed(s);
    }
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    s.removeListener(_driveAutoSave);
    recorder.dispose();
    assistant.dispose();
    super.dispose();
  }

  AssistantCommand parseVoice(String text) => parseAssistantCommand(
    text,
    customers: [
      for (final c in s.customers)
        AssistantCustomer(id: c.id, name: c.name, rate: c.rate),
    ],
    suppliers: [
      for (final sup in s.suppliers)
        AssistantSupplier(id: sup.id, name: sup.name),
    ],
    defaultRate: s.defaultRate,
  );

  void showParsed(String text) {
    final cmd = parseVoice(text);
    pendingCommand = cmd;
    final lines = [cmd.confirmation.title, ...cmd.confirmation.lines];
    assistant.showConfirmation(
      transcript: text,
      summary: lines.join('\n'),
      canConfirm: cmd.isComplete || cmd.intent == AssistantIntent.report,
    );
  }

  Future<void> startRecording() async {
    try {
      if (!VoiceService.supported) {
        assistant.setError(
          'Voice model is not supported on this phone. Type instead. / '
          'اس فون پر وائس ماڈل نہیں چلے گا، لکھ کر بھیجیں۔',
        );
        return;
      }
      if (!await recorder.hasPermission()) {
        assistant.setError(
          'Microphone permission needed / مائیک اجازت درکار ہے',
        );
        return;
      }
      final dir = await getTemporaryDirectory();
      recordingPath =
          '${dir.path}/mughal-voice-${DateTime.now().millisecondsSinceEpoch}.wav';
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
        ),
        path: recordingPath!,
      );
      assistant.setRecording();
    } catch (_) {
      assistant.setError('Recording failed / ریکارڈنگ نہیں ہوئی');
    }
  }

  Future<void> stopRecording() async {
    try {
      assistant.setTranscribing();
      final path = await recorder.stop() ?? recordingPath;
      if (path == null) throw Exception('no recording');
      final text = await VoiceService.transcribeFile(path);
      if (text.trim().isEmpty) {
        assistant.setError(
          'Voice not understood, try again or type. / آواز سمجھ نہیں آئی۔',
        );
        return;
      }
      showParsed(text);
    } catch (_) {
      assistant.setError(
        'Voice model/download failed. Type instead. / '
        'وائس ماڈل نہیں چلا، لکھ کر بھیجیں۔',
      );
    }
  }

  Future<void> confirmAssistant(String text) async {
    final cmd = parseVoice(text);
    pendingCommand = cmd;
    if (cmd.intent == AssistantIntent.report) {
      final days = cmd.reportDays ?? 7;
      final report = buildRangeReport(s, d, days);
      assistant.reset();
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('$days Days Report / $days دن رپورٹ'),
          content: SingleChildScrollView(child: Text(report)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close / بند کریں'),
            ),
            OutlinedButton(
              onPressed: () => openWhatsApp(s.whatsappNumber, report),
              child: Text('WhatsApp ${displayPhone(s.whatsappNumber)}'),
            ),
            OutlinedButton(
              onPressed: () => openWhatsApp(s.reportWhatsappNumber, report),
              child: Text('WhatsApp ${displayPhone(s.reportWhatsappNumber)}'),
            ),
          ],
        ),
      );
      return;
    }
    if (!cmd.isComplete || cmd.entryType == null) {
      showParsed(text);
      return;
    }
    final entryDate = dateKey(date.add(Duration(days: cmd.dateOffsetDays)));
    s.addEntry(
      DairyEntry(
        id: newId(),
        date: entryDate,
        type: cmd.entryType!,
        qty: cmd.entryType == EType.dayClose
            ? dayCloseExpectedCash(
                s.entries.map((e) => ExtraEntry.fromMap(e.toJson())).toList(),
                entryDate,
              ).expectedCash
            : (cmd.entryType == EType.chillerTemp
                  ? (cmd.temperatureC ?? cmd.qtyKg ?? 0)
                  : (cmd.qtyKg ?? 0)),
        rate: cmd.rate ?? 0,
        amount:
            cmd.intent == AssistantIntent.payment ||
                cmd.intent == AssistantIntent.expense ||
                cmd.entryType == EType.supplierPurchase ||
                cmd.entryType == EType.supplierPayment ||
                cmd.entryType == EType.dayClose
            ? (cmd.amount ?? 0)
            : 0,
        shop: cmd.shop,
        customerId: cmd.customerId,
        dest: cmd.dest,
        session: cmd.session?.value,
        milkUsed: cmd.milkUsedKg ?? 0,
        note: cmd.note,
        createdAt: DateTime.now().toIso8601String(),
        payMode: cmd.payMode,
        refId: cmd.supplierId,
      ),
    );
    if (cmd.entryType == EType.supplierPurchase && (cmd.qtyKg ?? 0) > 0) {
      // Supplier se wanda khareed stock mein bhi aaye.
      s.addEntry(
        DairyEntry(
          id: newId(),
          date: entryDate,
          type: EType.wandaIn,
          qty: cmd.entryType == EType.dayClose
              ? dayCloseExpectedCash(
                  s.entries.map((e) => ExtraEntry.fromMap(e.toJson())).toList(),
                  entryDate,
                ).expectedCash
              : (cmd.entryType == EType.chillerTemp
                    ? (cmd.temperatureC ?? cmd.qtyKg ?? 0)
                    : (cmd.qtyKg ?? 0)),
          rate: cmd.rate ?? 0,
          amount: cmd.amount ?? 0,
          note: 'Supplier ${cmd.supplierName ?? ''}',
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
    }
    assistant.reset();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entry saved / انٹری محفوظ ہو گئی')),
      );
    }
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
      DashboardTab(
        store: s,
        date: d,
        onOpenTab: (i) => setState(() => tab = i),
      ),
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
            label: Text(
              d,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => showSettings(context, s),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, box) {
          final maxX = (box.maxWidth - 64).clamp(0.0, double.infinity);
          final maxY = (box.maxHeight - 64).clamp(0.0, double.infinity);
          var mx = s.micX < 0 ? maxX - 8 : s.micX.clamp(0.0, maxX);
          var my = s.micY < 0 ? maxY - 8 : s.micY.clamp(0.0, maxY);
          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.04, 0.02),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey('$tab-$d'),
                    child: pages[tab],
                  ),
                ),
              ),
              Positioned(
                left: mx,
                top: my,
                child: GestureDetector(
                  // Mic button movable: pakad kar aage peeche karein, tap se assistant.
                  onPanUpdate: (det) {
                    mx = (mx + det.delta.dx).clamp(0.0, maxX);
                    my = (my + det.delta.dy).clamp(0.0, maxY);
                    s.setMicPosition(mx, my);
                  },
                  child: AssistantMicButton(
                    controller: assistant,
                    onStartRecord: startRecording,
                    onStopRecord: stopRecording,
                    onTextSubmit: showParsed,
                    onConfirm: confirmAssistant,
                    onCancel: () {
                      pendingCommand = null;
                      assistant.reset();
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.agriculture), label: 'Farm'),
          NavigationDestination(icon: Icon(Icons.store), label: 'Shop / شاپ'),
          NavigationDestination(icon: Icon(Icons.book), label: 'Khata / کھاتہ'),
          NavigationDestination(icon: Icon(Icons.summarize), label: 'Report'),
        ],
      ),
    );
  }
}

Future<void> showChillerAlert(
  BuildContext context,
  DairyStore s,
  String date,
) async {
  final text = buildChillerThreeDayReport(s, date);
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Chiller Alert / چلر الرٹ'),
      content: SingleChildScrollView(child: Text(text)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Later / بعد میں'),
        ),
        OutlinedButton(
          onPressed: () => openWhatsApp(s.whatsappNumber, text),
          child: Text('WhatsApp ${displayPhone(s.whatsappNumber)}'),
        ),
        OutlinedButton(
          onPressed: () => openWhatsApp(s.reportWhatsappNumber, text),
          child: Text('WhatsApp ${displayPhone(s.reportWhatsappNumber)}'),
        ),
        FilledButton(
          onPressed: () {
            s.markChillerCleared(date);
            Navigator.pop(ctx);
          },
          child: const Text('Cleared + Account Done / صاف + حساب مکمل'),
        ),
      ],
    ),
  );
}

/// iPad par share sheet ko popover anchor chahiye, warna share fail/crash
/// hota hai (TARGETED_DEVICE_FAMILY iPhone+iPad hai). Screen center anchor.
Rect shareOriginOf(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return Rect.fromCenter(
    center: Offset(size.width / 2, size.height / 2),
    width: 1,
    height: 1,
  );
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
  final origin = shareOriginOf(context);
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
        sharePositionOrigin: origin,
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup export failed / بیک اپ نہیں ہوا')),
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
        title: const Text('Restore Backup? / بیک اپ بحال کریں؟'),
        content: const Text(
          'Current record will be replaced by backup record. / موجودہ ریکارڈ بدل جائے گا۔',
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
          restored
              ? 'Backup restored / بیک اپ بحال ہو گیا'
              : 'Invalid backup file / غلط بیک اپ فائل',
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backup restore failed / بیک اپ بحال نہیں ہوا'),
        ),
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
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: numCtl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'WhatsApp Number 1 / واٹس ایپ نمبر 1 (923...)',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reportNumCtl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText:
                    'Daily Report WhatsApp / روزانہ رپورٹ واٹس ایپ (923...)',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: rateCtl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Default Rate Rs/kg / بنیادی ریٹ',
              ),
            ),
            const SizedBox(height: 14),
            AnimatedBuilder(
              animation: s,
              builder: (_, _) => Text(
                s.syncStatus,
                style: const TextStyle(
                  color: kGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final ok = await DairySync.syncNow();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Sync ho gaya / سنک ہو گیا'
                            : 'Internet check karein / انٹرنیٹ دیکھیں',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.sync),
              label: const Text('Sync Now — Sab Mobiles / ابھی سنک کریں'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(context);
                final ok = await DriveSync.connectAndSync(s);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Google Drive auto-save is ON / گوگل ڈرائیو آٹو سیو آن ہے'
                            : 'Google Drive could not connect / گوگل ڈرائیو کنیکٹ نہیں ہوا',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.cloud_sync),
              label: const Text(
                'Turn ON Google Drive Auto-save / آٹو سیو آن کریں',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(context);
                await exportDriveBackup(context, s);
              },
              icon: const Icon(Icons.cloud_upload),
              label: const Text('Export Google Drive Backup / بیک اپ بھیجیں'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(context);
                await restoreDriveBackup(context, s);
              },
              icon: const Icon(Icons.cloud_download),
              label: const Text('Restore from Google Drive / بحال کریں'),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder(
              valueListenable: DriveSync.statusNotifier,
              builder: (_, st, _) => Text(
                st?.labelEnUr ?? 'Drive status / ڈرائیو حالت',
                style: const TextStyle(
                  color: kGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final ok = await DriveSync.enableMidnightBackup(s);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Midnight Drive backup ON / رات 12 بجے بیک اپ آن'
                            : (DriveSync.statusNotifier.value?.labelEnUr ??
                                  'Drive connect nahi hua'),
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.nightlight_round),
              label: const Text('12 AM Drive Backup ON / رات 12 بجے بیک اپ'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await DriveSync.disconnect();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Drive disconnected / ڈرائیو منقطع'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.cloud_off),
              label: const Text('Disconnect Drive / ڈرائیو بند کریں'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                shareExport(context, entriesExportFile(s));
              },
              icon: const Icon(Icons.table_chart),
              label: const Text('Excel CSV Export / ایکسل بھیجیں'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await VoiceService.ensureModel();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Jaani ready / جانی تیار ہے'),
                      ),
                    );
                  }
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Voice model download failed / ماڈل ڈاؤن لوڈ نہیں ہوا',
                        ),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.mic),
              label: const Text(
                'Jaani Urdu Voice Model (135 MB) / جانی اردو ماڈل',
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              VoiceService.attribution,
              style: TextStyle(color: kMuted, fontSize: 11),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                UpdateService.checkAndShow(context, manual: true);
              },
              icon: const Icon(Icons.system_update),
              label: const Text('Check for Updates / اپڈیٹ دیکھیں'),
            ),
            const SizedBox(height: 6),
            if (s.rateHistory.isNotEmpty)
              Text(
                'Rate History: ${s.rateHistory.last}',
                style: const TextStyle(color: kMuted, fontSize: 11),
              ),
            const Text(
              'Version $kAppVersionName  •  App Developed By Jaani',
              style: TextStyle(
                color: kGreen,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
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
                  content: Text(
                    'Enter correct WhatsApp number and rate / درست نمبر اور ریٹ لکھیں',
                  ),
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

Widget statCard(
  String title,
  String value,
  IconData icon, {
  VoidCallback? onTap,
}) => MotionIn(
  child: Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: kGoldSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: kGreen, size: 19),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AnimatedValue(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: kGreen,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kMuted, fontSize: 13),
            ),
          ],
        ),
      ),
    ),
  ),
);

// ---------------- v1.0.7 helpers ----------------
Future<bool> confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete? / حذف کریں؟'),
      content: Text(
        '$what\nEdit karke theek bhi kar sakte hain. / ایڈٹ کر کے ٹھیک بھی کر سکتے ہیں۔',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel / منسوخ'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete / حذف'),
        ),
      ],
    ),
  );
  return ok == true;
}

void deleteWithUndo(BuildContext context, DairyStore s, DairyEntry e) async {
  if (!await confirmDelete(context, entryTitle(s, e))) return;
  final removed = s.deleteEntryWithMirror(e.id);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Deleted / حذف ہو گیا'),
        action: SnackBarAction(
          label: 'Undo / واپس',
          onPressed: () => s.restoreEntries(removed),
        ),
      ),
    );
  }
}

Future<void> shareExport(BuildContext context, ExportFile f) async {
  final origin = shareOriginOf(context);
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${f.fileName}');
  await file.writeAsBytes(f.bytes);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: f.mimeType)],
      subject: f.fileName,
      sharePositionOrigin: origin,
    ),
  );
}

/// Supplier khata page (wanda/dawai udhaar).
class SupplierPage extends StatelessWidget {
  const SupplierPage({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (_, _) {
      final s = store;
      return Scaffold(
        appBar: AppBar(title: const Text('Supplier Khata / سپلائر کھاتہ')),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                SmallIconButton(
                  icon: Icons.person_add,
                  label: 'Add Supplier',
                  urduLabel: 'سپلائر',
                  onTap: () => _addSupplier(context, s),
                ),
                SmallIconButton(
                  icon: Icons.file_download,
                  label: 'Excel CSV',
                  urduLabel: 'ایکسل',
                  onTap: () => shareExport(
                    context,
                    suppliersExportFile(
                      s.suppliers.map((x) => x.toJson()).toList(),
                      s.entries.map((e) => e.toJson()).toList(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (s.activeSuppliers.isEmpty)
              const Text('No supplier yet / ابھی کوئی سپلائر نہیں'),
            for (final sup in s.activeSuppliers)
              Card(
                child: ListTile(
                  title: Text(
                    '${sup.name} (${sup.kind})',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text(
                    'Baqaya / بقایا: ${fmtRs(s.supplierBalance(sup.id, date))}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  trailing: Wrap(
                    spacing: 2,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.add_shopping_cart),
                        tooltip: 'Purchase / خرید',
                        onPressed: () => showEntryDialog(
                          context,
                          s,
                          date,
                          type: EType.supplierPurchase,
                          title: '${sup.name} Purchase / خرید',
                          askAmount: true,
                          supplierId: sup.id,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.payments),
                        tooltip: 'Payment / ادائیگی',
                        onPressed: () => showEntryDialog(
                          context,
                          s,
                          date,
                          type: EType.supplierPayment,
                          title: '${sup.name} Payment / ادائیگی',
                          askAmount: true,
                          supplierId: sup.id,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chat),
                        tooltip: 'WhatsApp',
                        onPressed: sup.phone.isEmpty
                            ? null
                            : () => openWhatsApp(
                                sup.phone,
                                buildSupplierStatement(
                                  sup.toJson(),
                                  s.entries.map((e) => e.toJson()).toList(),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            entryList(
              context,
              s,
              s.entries
                  .where(
                    (e) =>
                        e.type == EType.supplierPurchase ||
                        e.type == EType.supplierPayment,
                  )
                  .toList(),
            ),
          ],
        ),
      );
    },
  );
  void _addSupplier(BuildContext context, DairyStore s) {
    final name = TextEditingController();
    final phone = TextEditingController();
    final bal = TextEditingController(text: '0');
    String kind = 'wanda';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('New Supplier / نیا سپلائر'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Name / نام'),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'WhatsApp / واٹس ایپ',
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: kind,
                decoration: const InputDecoration(labelText: 'Type / قسم'),
                items: const [
                  DropdownMenuItem(value: 'wanda', child: Text('Wanda / ونڈا')),
                  DropdownMenuItem(
                    value: 'medicine',
                    child: Text('Medicine / دوائی'),
                  ),
                  DropdownMenuItem(value: 'other', child: Text('Other / اور')),
                ],
                onChanged: (v) => setSt(() => kind = v ?? 'wanda'),
              ),
              TextField(
                controller: bal,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Previous Balance / پچھلا بقایا',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                s.addSupplier(
                  Supplier(
                    id: newId(),
                    name: name.text.trim(),
                    phone: phone.text.trim(),
                    kind: kind,
                    openingBalance: parseNum(bal.text) ?? 0,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Add / شامل'),
            ),
          ],
        ),
      ),
    );
  }
}

void showDayClose(BuildContext context, DairyStore s, String date) {
  final expected = dayCloseExpectedCash(
    s.entries.map((e) => ExtraEntry.fromMap(e.toJson())).toList(),
    date,
  ).expectedCash;
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Day Close / دن بند'),
      content: DayCloseCard(
        expectedCash: expected,
        onSave: (actual, diff, note) {
          s.addEntry(
            DairyEntry(
              id: newId(),
              date: date,
              type: EType.dayClose,
              qty: expected,
              amount: actual,
              note: note,
              createdAt: DateTime.now().toIso8601String(),
            ),
          );
          Navigator.pop(ctx);
        },
      ),
    ),
  );
}

class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.store,
    required this.date,
    required this.onOpenTab,
  });
  final DairyStore store;
  final String date;
  final ValueChanged<int> onOpenTab;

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
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Date: $date',
                      style: const TextStyle(color: kGoldSoft),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cash Received / کیش وصول: ${fmtRs(s.totalCashReceived(date))}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DashboardStrip(
          milkKg: s.farmTotal(date),
          saleRs: s.totalSaleAmount(date),
          cashRs: s.totalCashReceived(date),
          totalDueRs: s.totalDues(date),
          chillerKg: s.chillerBalance(date),
          syncStatus: s.syncStatus,
          backupStatus: null,
          onTapDue: () => onOpenTab(3),
          onTapChiller: () => onOpenTab(1),
        ),
        EntryMissBanner(
          missed: missSessions(s.entries, date, DateTime.now().hour),
          onTapSession: (_) => onOpenTab(1),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            SmallIconButton(
              icon: Icons.chat,
              label: 'WhatsApp',
              urduLabel: displayPhone(s.whatsappNumber),
              onTap: () => openWhatsApp(
                s.whatsappNumber,
                'Assalam o Alaikum, Mughal Dairy Milk',
              ),
            ),
            SmallIconButton(
              icon: Icons.summarize,
              label: 'Report',
              urduLabel: 'رپورٹ',
              onTap: () => onOpenTab(4),
            ),
            SmallIconButton(
              icon: Icons.cloud_upload,
              label: 'Drive Backup',
              urduLabel: 'ڈرائیو بیک اپ',
              onTap: () async {
                final ok = await DriveSync.enableMidnightBackup(s);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Drive midnight backup ON / رات 12 بجے بیک اپ آن'
                            : (DriveSync.statusNotifier.value?.labelEnUr ??
                                  'Drive connect nahi hua / ڈرائیو کنیکٹ نہیں ہوا'),
                      ),
                    ),
                  );
                }
              },
            ),
            SmallIconButton(
              icon: Icons.table_chart,
              label: 'Excel CSV',
              urduLabel: 'ایکسل',
              onTap: () => shareExport(context, entriesExportFile(s)),
            ),
            SmallIconButton(
              icon: Icons.local_shipping,
              label: 'Supplier',
              urduLabel: 'سپلائر',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SupplierPage(store: s, date: date),
                ),
              ),
            ),
            SmallIconButton(
              icon: Icons.lock_clock,
              label: 'Day Close',
              urduLabel: 'دن بند',
              onTap: () => showDayClose(context, s, date),
            ),
          ],
        ),
        sectionTitle('Today Summary / آج کا خلاصہ'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.22,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            statCard(
              'Farm Milk Today / فارم دودھ',
              fmtKg(s.farmTotal(date)),
              Icons.pets,
              onTap: () => onOpenTab(1),
            ),
            statCard(
              'Chiller Balance / چلر بیلنس',
              fmtKg(s.chillerBalance(date)),
              Icons.ac_unit,
              onTap: () => onOpenTab(1),
            ),
            statCard(
              'Shop Remaining / شاپ بچا',
              fmtKg(s.shopRemaining(date, 1)),
              Icons.store,
              onTap: () => onOpenTab(2),
            ),
            statCard(
              'Cash Received Today / کیش وصول',
              fmtRs(s.totalCashReceived(date)),
              Icons.payments,
              onTap: () => onOpenTab(4),
            ),
            statCard(
              'Khata Credit Today / کھاتہ ادھار',
              fmtRs(s.khataSaleAmount(date)),
              Icons.book,
              onTap: () => onOpenTab(3),
            ),
            statCard(
              'Total Balance Due / کل بقایا',
              fmtRs(s.totalDues(date)),
              Icons.account_balance_wallet,
              onTap: () => onOpenTab(3),
            ),
            statCard(
              'Yogurt Remaining / دہی بچی',
              fmtKg(s.dahiRemaining(date)),
              Icons.icecream,
              onTap: () => onOpenTab(2),
            ),
          ],
        ),
        sectionTitle('Profit & Cash / منافع اور کیش'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Sale / کل سیل: ${fmtRs(s.totalSaleAmount(date))}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  'Expenses / خرچے: ${fmtRs(s.expenses(date))} '
                  '(Farm ${fmtRs(s.expensesFor(date, dest: 'farm'))}, '
                  'Shop ${fmtRs(s.expensesFor(date, dest: 'shop1'))}'
                  '${s.expensesFor(date, dest: 'shop2') > 0 ? ', Shop2 purana/history ${fmtRs(s.expensesFor(date, dest: 'shop2'))}' : ''})',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  'Profit / منافع: ${fmtRs(s.profit(date))} • '
                  'Cost/kg Rs ${s.costPerKg(date).toStringAsFixed(1)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: kGreen,
                  ),
                ),
                Text(
                  'Cash Closing / کیش بند: ${fmtRs(s.cashClosing(date))}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (s.milkDifference(date).abs() > 0.5)
                  Text(
                    'Milk Difference / دودھ فرق: ${fmtKg(s.milkDifference(date))} — check karein',
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                const SizedBox(height: 10),
                const Text(
                  'Last 7 Days Sale / پچھلے 7 دن سیل',
                  style: TextStyle(fontWeight: FontWeight.w900, color: kGreen),
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (_) {
                    final end = DateTime.tryParse(date) ?? DateTime.now();
                    final days = [
                      for (var i = 6; i >= 0; i--)
                        dateKey(end.subtract(Duration(days: i))),
                    ];
                    final vals = [for (final d in days) s.totalSaleAmount(d)];
                    final maxV = vals.fold(1.0, (a, b) => b > a ? b : a);
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < days.length; i++)
                          Expanded(
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 550),
                                  curve: Curves.easeOutCubic,
                                  height: 8 + 56 * (vals[i] / maxV),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: kGreen,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  days[i].substring(8),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: kMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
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
  String qtyLabel = 'Quantity (kg) / مقدار',
  String? initialSession,
  double? initialRate,
  double? initialQty,
  String? fixedDest,
  String? expenseDest,
  DairyEntry? existing,
  String? supplierId,
}) async {
  final isEdit = existing != null;
  if (isEdit) {
    type = existing.type;
    shop = existing.shop;
    customerId = existing.customerId;
    supplierId = existing.refId ?? supplierId;
  }
  final qtyCtl = TextEditingController(
    text:
        (existing?.qty ?? initialQty) != null &&
            (existing?.qty ?? initialQty)! > 0
        ? (existing?.qty ?? initialQty)!.toStringAsFixed(
            (existing?.qty ?? initialQty)! ==
                    (existing?.qty ?? initialQty)!.roundToDouble()
                ? 0
                : 1,
          )
        : '',
  );
  final rateCtl = TextEditingController(
    text:
        ((existing != null && existing.rate > 0)
                ? existing.rate
                : (initialRate ??
                      (customerId != null
                          ? (s.customerById(customerId)?.rate ?? s.defaultRate)
                          : s.defaultRate)))
            .toStringAsFixed(0),
  );
  final amountCtl = TextEditingController(
    text: existing != null && existing.amount != 0
        ? existing.amount.toStringAsFixed(0)
        : '',
  );
  final milkCtl = TextEditingController(
    text: existing != null && existing.milkUsed != 0
        ? existing.milkUsed.toStringAsFixed(1)
        : '',
  );
  final noteCtl = TextEditingController(text: existing?.note ?? '');
  String session = existing?.session ?? initialSession ?? 'subah';
  String dest = existing?.dest ?? fixedDest ?? 'shop1';
  if (dest == 'shop2' && existing == null) dest = 'shop1';
  String expDest =
      expenseDest ?? existing?.dest ?? (shop != null ? 'shop$shop' : 'farm');
  String payMode = (existing?.payMode.isNotEmpty ?? false)
      ? existing!.payMode
      : 'cash';
  String? error;
  String entryDate = existing?.date ?? date;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) {
        final qty = parseNum(qtyCtl.text) ?? 0;
        final rate = parseNum(rateCtl.text) ?? 0;
        return AlertDialog(
          title: Text(isEdit ? 'Edit / ترمیم: $title' : title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EntryDateField(
                  date: entryDate,
                  onChanged: (d) => setSt(() => entryDate = d),
                ),
                const SizedBox(height: 14),
                if (askSession)
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'subah',
                        label: Text('Morning / صبح'),
                      ),
                      ButtonSegment(
                        value: 'dopahar',
                        label: Text('Afternoon / دوپہر'),
                      ),
                      ButtonSegment(
                        value: 'shaam',
                        label: Text('Evening / شام'),
                      ),
                    ],
                    selected: {session},
                    onSelectionChanged: (v) => setSt(() => session = v.first),
                  ),
                const SizedBox(height: 14),
                if (askDest && fixedDest == null)
                  DropdownButtonFormField<String>(
                    initialValue: dest,
                    decoration: const InputDecoration(
                      labelText: 'Destination / کہاں گیا',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'shop1',
                        child: Text('Shop / شاپ'),
                      ),
                      if (existing?.dest == 'shop2')
                        const DropdownMenuItem(
                          value: 'shop2',
                          child: Text('Shop2 purana/history'),
                        ),
                      DropdownMenuItem(value: 'khata', child: Text('Khata')),
                      DropdownMenuItem(value: 'dahi', child: Text('Dahi')),
                      DropdownMenuItem(
                        value: 'home',
                        child: Text('Home Use / گھر'),
                      ),
                      DropdownMenuItem(
                        value: 'calf',
                        child: Text('Calf / بچھڑا'),
                      ),
                      DropdownMenuItem(
                        value: 'free',
                        child: Text('Free/Sample / مفت'),
                      ),
                      DropdownMenuItem(
                        value: 'wastage',
                        child: Text('Wastage'),
                      ),
                    ],
                    onChanged: (v) => setSt(() => dest = v ?? 'shop1'),
                  ),
                const SizedBox(height: 14),
                if (askRate) ...[
                  TextField(
                    controller: rateCtl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Rate Rs/kg / ریٹ',
                    ),
                    onChanged: (_) => setSt(() {}),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final r in [160, 165, 170, 180, 200])
                        ChoiceChip(
                          label: Text(
                            '$r',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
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
                      'Total Amount / کل رقم: ${fmtRs(qty * rate)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: kGreen,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (!askAmount)
                  TextField(
                    controller: qtyCtl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(labelText: qtyLabel),
                    onChanged: (_) => setSt(() {}),
                  ),
                if (askMilkUsed) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: milkCtl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Milk Used (kg) / دودھ لگا',
                    ),
                  ),
                ],
                if (askAmount)
                  TextField(
                    controller: amountCtl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Amount Rs / رقم',
                    ),
                  ),
                if (type == EType.expense) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: expDest,
                    decoration: const InputDecoration(
                      labelText: 'Expense Place / خرچہ کہاں',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'farm',
                        child: Text('Farm / فارم'),
                      ),
                      DropdownMenuItem(
                        value: 'shop1',
                        child: Text('Shop / شاپ'),
                      ),
                      if (existing?.dest == 'shop2')
                        const DropdownMenuItem(
                          value: 'shop2',
                          child: Text('Shop2 purana/history'),
                        ),
                      DropdownMenuItem(
                        value: 'general',
                        child: Text('General / عام'),
                      ),
                    ],
                    onChanged: (v) => setSt(() => expDest = v ?? 'farm'),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final c in [
                        'Wanda/Feed',
                        'Vet/Medicine',
                        'Labour',
                        'Bijli',
                        'Diesel',
                        'Transport',
                        'Rent',
                        'Misc',
                      ])
                        ChoiceChip(
                          label: Text(c),
                          selected: noteCtl.text == c,
                          onSelected: (_) => setSt(() => noteCtl.text = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Time / وقت: ${TimeOfDay.now().format(ctx)} (auto note)',
                    style: const TextStyle(color: kMuted, fontSize: 12),
                  ),
                ],
                if (type == EType.payment ||
                    type == EType.shopSale ||
                    type == EType.dahiSale ||
                    type == EType.expense ||
                    type == EType.supplierPayment) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: payMode,
                    decoration: const InputDecoration(
                      labelText: 'Payment Mode / ادائیگی طریقہ',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'cash',
                        child: Text('Cash / نقد'),
                      ),
                      DropdownMenuItem(
                        value: 'jazzcash',
                        child: Text('JazzCash'),
                      ),
                      DropdownMenuItem(
                        value: 'easypaisa',
                        child: Text('Easypaisa'),
                      ),
                      DropdownMenuItem(
                        value: 'bank',
                        child: Text('Bank / بینک'),
                      ),
                    ],
                    onChanged: (v) => setSt(() => payMode = v ?? 'cash'),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtl,
                  decoration: InputDecoration(
                    labelText: type == EType.expense
                        ? 'Expense Note / خرچہ تفصیل (kis cheez par)'
                        : 'Note (Optional) / نوٹ',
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
              onPressed: () async {
                final amount = parseNum(amountCtl.text) ?? 0;
                final milk = parseNum(milkCtl.text) ?? 0;
                final bad = askAmount
                    ? amount <= 0 ||
                          (type == EType.expense && noteCtl.text.trim().isEmpty)
                    : qty <= 0 || (askRate && rate <= 0) || milk < 0;
                if (bad) {
                  setSt(
                    () => error = askAmount
                        ? 'Enter amount and expense note / رقم اور خرچہ تفصیل لکھیں'
                        : 'Enter correct quantity${askRate ? ' and rate' : ''} / درست مقدار لکھیں',
                  );
                  return;
                }
                final entry = DairyEntry(
                  id: existing?.id ?? newId(),
                  date: entryDate,
                  type: type,
                  qty: askAmount ? (existing?.qty ?? 0) : qty,
                  rate: askRate ? rate : (existing?.rate ?? 0),
                  amount: askAmount ? amount : 0,
                  shop: type == EType.expense
                      ? (expDest == 'shop1'
                            ? 1
                            : (expDest == 'shop2' ? 2 : null))
                      : (existing?.shop ?? (shop == 2 ? 1 : shop)),
                  customerId: customerId,
                  dest: type == EType.expense
                      ? expDest
                      : (askDest ? dest : existing?.dest),
                  session: askSession ? session : existing?.session,
                  milkUsed: milk,
                  note: noteCtl.text.trim(),
                  createdAt: existing?.createdAt.isNotEmpty == true
                      ? existing!.createdAt
                      : DateTime.now().toIso8601String(),
                  payMode: payMode,
                  refId: supplierId ?? existing?.refId,
                );
                final warnings = s.validateEntry(entry);
                if (warnings.isNotEmpty) {
                  final go = await showDialog<bool>(
                    context: ctx,
                    builder: (c2) => AlertDialog(
                      title: const Text('Check Entry / انٹری دیکھیں'),
                      content: Text(warnings.map((w) => w.message).join('\n')),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c2, false),
                          child: const Text('Back / واپس'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(c2, true),
                          child: const Text('Save Anyway / پھر بھی محفوظ'),
                        ),
                      ],
                    ),
                  );
                  if (go != true) return;
                }
                if (isEdit) {
                  s.updateEntry(entry);
                } else {
                  s.addEntry(entry);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isEdit
                            ? 'Updated / ترمیم ہو گئی'
                            : 'Saved / محفوظ ہو گیا',
                      ),
                      action: isEdit
                          ? null
                          : SnackBarAction(
                              label: 'Undo / واپس',
                              onPressed: () =>
                                  s.deleteEntryWithMirror(entry.id),
                            ),
                    ),
                  );
                }
              },
              child: Text(isEdit ? 'Save Edit / محفوظ' : 'Add / شامل'),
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
      return 'Farm Milk / فارم دودھ (${e.session ?? ''})';
    case EType.chillerIn:
      return 'Chiller IN (${e.session ?? 'waqt nahi'})';
    case EType.chillerOut:
      return 'Chiller OUT (${e.session ?? 'waqt nahi'}) → ${e.dest}';
    case EType.shopSale:
      return 'Shop ${e.shop} sale @ ${e.rate.toStringAsFixed(0)}';
    case EType.khataSale:
      return 'Khata: ${s.customerById(e.customerId)?.name ?? ''} @ ${e.rate.toStringAsFixed(0)}';
    case EType.dahiMade:
      return 'Yogurt Made / دہی بنی (milk ${fmtKg(e.milkUsed)})';
    case EType.dahiSale:
      return e.shop != null
          ? 'Shop ${e.shop} Yogurt Sale / دہی سیل @ ${e.rate.toStringAsFixed(0)}'
          : 'Khata Yogurt / کھاتہ دہی: ${s.customerById(e.customerId)?.name ?? ''}';
    case EType.payment:
      return 'Payment: ${s.customerById(e.customerId)?.name ?? ''}';
    case EType.wastage:
      return 'Wastage ${e.shop != null ? 'Shop ${e.shop}' : ''}';
    case EType.expense:
      return 'Expense / خرچہ (${e.dest ?? 'general'}) ${e.note}';
    case EType.supplierPurchase:
      return 'Supplier Purchase / سپلائر خرید ${e.note}';
    case EType.supplierPayment:
      return 'Supplier Payment / سپلائر ادائیگی';
    case EType.dayClose:
      return 'Day Close / دن بند';
    case EType.chillerTemp:
      return 'Chiller Temperature / چلر درجہ حرارت (${e.session ?? ''})';
    case EType.chillerClean:
      return 'Chiller Cleaned / چلر صفائی';
    default:
      return e.type;
  }
}

void pickEntry(BuildContext context, DairyStore s, List<DairyEntry> list) {
  if (list.isEmpty) return;
  if (list.length == 1) {
    editEntry(context, s, list.first);
    return;
  }
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Entry Chunein / انٹری چنیں'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in list)
            ListTile(
              title: Text(
                entryTitle(s, e),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${e.date} ${e.session ?? ''} • ${fmtKg(e.qty)} • ${fmtRs(e.total)}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  Navigator.pop(ctx);
                  deleteWithUndo(context, s, e);
                },
              ),
              onTap: () {
                Navigator.pop(ctx);
                editEntry(context, s, e);
              },
            ),
        ],
      ),
    ),
  );
}

void editEntry(BuildContext context, DairyStore s, DairyEntry e) {
  showEntryDialog(
    context,
    s,
    e.date,
    type: e.type,
    title: entryTitle(s, e),
    shop: e.shop,
    customerId: e.customerId,
    askRate:
        e.rate > 0 ||
        e.type == EType.shopSale ||
        e.type == EType.khataSale ||
        e.type == EType.dahiSale,
    askAmount:
        e.type == EType.payment ||
        e.type == EType.expense ||
        e.type == EType.supplierPurchase ||
        e.type == EType.supplierPayment,
    askSession: e.session != null,
    askDest: e.type == EType.chillerOut,
    askMilkUsed: e.type == EType.dahiMade,
    existing: e,
  );
}

Widget entryList(BuildContext context, DairyStore s, List<DairyEntry> list) {
  if (list.isEmpty) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Text('No entry today / آج کوئی انٹری نہیں'),
    );
  }
  return Column(
    children: [
      for (final (i, e) in list.reversed.indexed)
        MotionIn(
          index: i,
          child: Card(
            child: ListTile(
              onTap: () => editEntry(context, s, e),
              title: Text(
                '${e.date} • ${entryTitle(s, e)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                [
                  if (e.note.isNotEmpty) e.note,
                  if (e.createdAt.length >= 16) e.createdAt.substring(11, 16),
                ].join(' • '),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e.type == EType.payment || e.type == EType.expense
                        ? fmtRs(e.total)
                        : '${fmtKg(e.qty)}${e.rate > 0 ? ' • ${fmtRs(e.total)}' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => editEntry(context, s, e),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => deleteWithUndo(context, s, e),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

Widget bigButton(String label, IconData icon, VoidCallback onTap) => MotionIn(
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Align(
      alignment: Alignment.centerLeft,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
      ),
    ),
  ),
);

String entryTime(DairyEntry e) =>
    e.createdAt.length >= 16 ? e.createdAt.substring(11, 16) : '';

Widget expenseSection(
  BuildContext context,
  DairyStore s,
  String date, {
  required String dest,
  int? shop,
  required String title,
}) {
  final list = s.expenseEntries(date, dest: dest);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 8),
      Text(
        '$title: ${fmtRs(s.expensesFor(date, dest: dest))}',
        style: const TextStyle(fontWeight: FontWeight.w900, color: kGreen),
      ),
      for (final e in list.reversed)
        ListTile(
          onTap: () => editEntry(context, s, e),
          dense: true,
          leading: const Icon(Icons.money_off, color: kGold),
          title: Text(
            '${e.note} • ${fmtRs(e.total)}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text('Time / وقت: ${entryTime(e)}'),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => deleteWithUndo(context, s, e),
          ),
        ),
      bigButton(
        'Add $title / خرچہ شامل کریں',
        Icons.money_off,
        () => showEntryDialog(
          context,
          s,
          date,
          type: EType.expense,
          title: title,
          shop: shop,
          askAmount: true,
          expenseDest: dest,
        ),
      ),
    ],
  );
}

// ---------------- Farm / Chiller tab ----------------

class FarmTab extends StatelessWidget {
  const FarmTab({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;
  @override
  Widget build(BuildContext context) => FarmMenuPage(
    showAppBar: false,
    wandaSubtitle: 'Stock / اسٹاک',
    staffSubtitle: 'Salary / تنخواہ',
    chillerSubtitle: 'Farm Milk + Chiller / فارم دودھ + چلر',
    onWanda: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Wanda / ونڈا')),
          body: AnimatedBuilder(
            animation: store,
            builder: (_, _) => ListView(
              padding: const EdgeInsets.all(12),
              children: [WandaCard(store: store, date: date)],
            ),
          ),
        ),
      ),
    ),
    onStaff: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Staff / اسٹاف')),
          body: AnimatedBuilder(
            animation: store,
            builder: (_, _) => ListView(
              padding: const EdgeInsets.all(12),
              children: [StaffCard(store: store, date: date)],
            ),
          ),
        ),
      ),
    ),
    onChiller: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Chiller / چلر')),
          body: AnimatedBuilder(
            animation: store,
            builder: (_, _) => ChillerPage(store: store, date: date),
          ),
        ),
      ),
    ),
  );
}

class ChillerPage extends StatelessWidget {
  const ChillerPage({super.key, required this.store, required this.date});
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
              e.type == EType.chillerOut ||
              e.type == EType.chillerTemp ||
              e.type == EType.chillerClean ||
              (e.type == EType.expense && e.dest == 'farm'),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            SmallIconButton(
              icon: Icons.thermostat,
              label: 'Temperature',
              urduLabel: 'درجہ حرارت',
              onTap: () => showEntryDialog(
                context,
                s,
                date,
                type: EType.chillerTemp,
                title: 'Chiller Temperature / درجہ حرارت',
                askSession: true,
                qtyLabel: 'Temperature °C / درجہ',
              ),
            ),
            SmallIconButton(
              icon: Icons.cleaning_services,
              label: 'Cleaned',
              urduLabel: 'صفائی ہو گئی',
              onTap: () {
                s.addEntry(
                  DairyEntry(
                    id: newId(),
                    date: date,
                    type: EType.chillerClean,
                    qty: 1,
                    createdAt: DateTime.now().toIso8601String(),
                  ),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chiller cleaning saved / صفائی محفوظ'),
                  ),
                );
              },
            ),
          ],
        ),
        Builder(
          builder: (_) {
            final extra = s.entries
                .map((e) => ExtraEntry.fromMap(e.toJson()))
                .toList();
            final temp = chillerTempStatus(extra, DateTime.parse(date));
            final clean = chillerCleanStatus(extra, DateTime.parse(date));
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Temp: ${temp.lastTempC?.toStringAsFixed(1) ?? '-'}°C${temp.isHigh ? ' HIGH / زیادہ' : ''} • Safai due: ${clean.dueDate ?? '-'}${clean.isDue ? ' DUE / لازم' : ''}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: (temp.isHigh || clean.isDue) ? Colors.red : kGreen,
                ),
              ),
            );
          },
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.28,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            statCard(
              'Farm Milk / فارم دودھ',
              fmtKg(s.farmTotal(date)),
              Icons.pets,
              onTap: () => showEntryDialog(
                context,
                s,
                date,
                type: EType.farm,
                title: 'Farm Milk / فارم دودھ',
                askSession: true,
              ),
            ),
            statCard(
              'Chiller Balance / چلر بیلنس',
              fmtKg(s.chillerBalance(date)),
              Icons.ac_unit,
              onTap: () => showEntryDialog(
                context,
                s,
                date,
                type: EType.chillerOut,
                title: 'Chiller Out / چلر سے نکلا',
                askSession: true,
                askDest: true,
              ),
            ),
            statCard(
              'Chiller In Today / چلر ان',
              fmtKg(s.chillerIn(date)),
              Icons.login,
              onTap: () => showEntryDialog(
                context,
                s,
                date,
                type: EType.chillerIn,
                title: 'Chiller In / چلر میں گیا',
                askSession: true,
              ),
            ),
            statCard(
              'Chiller Out Today / چلر آؤٹ',
              fmtKg(s.chillerOut(date)),
              Icons.logout,
              onTap: () => showEntryDialog(
                context,
                s,
                date,
                type: EType.chillerOut,
                title: 'Chiller Out / چلر سے نکلا',
                askSession: true,
                askDest: true,
              ),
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
                  'Chiller Three Times / چلر تین وقت',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: kGreen,
                  ),
                ),
                const SizedBox(height: 8),
                metricRow(
                  [
                    ('In Morning', fmtKg(s.chillerInSession(date, 'subah'))),
                    (
                      'In Afternoon',
                      fmtKg(s.chillerInSession(date, 'dopahar')),
                    ),
                    ('In Evening', fmtKg(s.chillerInSession(date, 'shaam'))),
                  ],
                  onTaps: [
                    for (final session in ['subah', 'dopahar', 'shaam'])
                      () => showEntryDialog(
                        context,
                        s,
                        date,
                        type: EType.chillerIn,
                        title: 'Chiller In / چلر میں گیا',
                        askSession: true,
                        initialSession: session,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                metricRow(
                  [
                    ('Out Morning', fmtKg(s.chillerOutSession(date, 'subah'))),
                    (
                      'Out Afternoon',
                      fmtKg(s.chillerOutSession(date, 'dopahar')),
                    ),
                    ('Out Evening', fmtKg(s.chillerOutSession(date, 'shaam'))),
                  ],
                  onTaps: [
                    for (final session in ['subah', 'dopahar', 'shaam'])
                      () => showEntryDialog(
                        context,
                        s,
                        date,
                        type: EType.chillerOut,
                        title: 'Chiller Out / چلر سے نکلا',
                        askSession: true,
                        askDest: true,
                        initialSession: session,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (s.chillerClearDue(date))
          Card(
            color: const Color(0xFFFFF3CD),
            child: ListTile(
              leading: const Icon(Icons.warning_amber, color: Colors.orange),
              title: const Text(
                'Chiller clear + account due / چلر صاف + حساب لازم',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              subtitle: const Text('3 days completed / تین دن مکمل'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showChillerAlert(context, s, date),
            ),
          ),
        bigButton(
          'Add Farm Milk / فارم دودھ شامل کریں',
          Icons.pets,
          () => showEntryDialog(
            context,
            s,
            date,
            type: EType.farm,
            title: 'Farm Milk / فارم دودھ',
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
            title: 'Chiller In / چلر میں گیا',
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
            title: 'Chiller Out / چلر سے نکلا',
            askSession: true,
            askDest: true,
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profit Today / آج منافع: ${fmtRs(s.profit(date))} • '
                  'Cost/kg: Rs ${s.costPerKg(date).toStringAsFixed(1)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: kGreen,
                  ),
                ),
                if (s.milkDifference(date).abs() > 0.5)
                  Text(
                    'Milk Difference Alert / دودھ فرق: ${fmtKg(s.milkDifference(date))} '
                    'farm doodh chiller mein enter nahi / hisab check karein',
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                expenseSection(
                  context,
                  s,
                  date,
                  dest: 'farm',
                  title: 'Farm Expenses / فارم خرچے',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        entryList(context, s, list),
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
    final rates = s.shopRateBreakdown(date, shop);
    void receivedDialog(String session) => showEntryDialog(
      context,
      s,
      date,
      type: EType.chillerOut,
      title: 'Shop Received / آیا',
      askSession: true,
      askDest: true,
      fixedDest: 'shop$shop',
      initialSession: session,
    );
    void saleDialog([double? rate]) => showEntryDialog(
      context,
      s,
      date,
      type: EType.shopSale,
      title: 'Shop Milk Sale / دودھ سیل',
      shop: shop,
      askRate: true,
      initialRate: rate,
    );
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
                  'Shop / شاپ',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: kGreen,
                  ),
                ),
                const Spacer(),
                Text(
                  fmtRs(s.shopSaleAmount(date, shop)),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Saare boxes clickable
            metricRow(
              [
                ('Received / آیا', fmtKg(s.shopReceived(date, shop))),
                ('Sold / سیل', fmtKg(s.shopSoldQty(date, shop))),
                ('Remaining / بچا', fmtKg(s.shopRemaining(date, shop))),
              ],
              onTaps: [
                () => receivedDialog('subah'),
                () => saleDialog(),
                () => showEntryDialog(
                  context,
                  s,
                  date,
                  type: EType.wastage,
                  title: 'Shop wastage / ضیاع',
                  shop: shop,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Received Three Times / تین وقت آیا',
              style: TextStyle(fontWeight: FontWeight.w900, color: kGreen),
            ),
            const SizedBox(height: 4),
            metricRow(
              [
                (
                  'Morning / صبح',
                  fmtKg(s.shopReceivedSession(date, shop, 'subah')),
                ),
                (
                  'Afternoon / دوپہر',
                  fmtKg(s.shopReceivedSession(date, shop, 'dopahar')),
                ),
                (
                  'Evening / شام',
                  fmtKg(s.shopReceivedSession(date, shop, 'shaam')),
                ),
              ],
              onTaps: [
                () => receivedDialog('subah'),
                () => receivedDialog('dopahar'),
                () => receivedDialog('shaam'),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Rate-wise Sale / ریٹ سیل (tap = entry)',
              style: TextStyle(fontWeight: FontWeight.w900, color: kGreen),
            ),
            const SizedBox(height: 4),
            metricRow(
              [
                for (final r in [165.0, 170.0, 180.0, 200.0])
                  (
                    'Rs ${r.round()}',
                    '${fmtKg(rates[r]?[0] ?? 0)}\n${fmtRs(rates[r]?[1] ?? 0)}',
                  ),
              ],
              onTaps: [
                for (final r in [165.0, 170.0, 180.0, 200.0])
                  () => saleDialog(r),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: kGoldSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Total Sale Amount / کل سیل رقم: ${fmtRs(s.shopSaleAmount(date, shop))}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: kGreen,
                ),
              ),
            ),
            bigButton(
              'Shop Milk Sale / دودھ سیل',
              Icons.sell,
              () => saleDialog(),
            ),
            bigButton(
              'Shop wastage / ضیاع',
              Icons.delete,
              () => showEntryDialog(
                context,
                s,
                date,
                type: EType.wastage,
                title: 'Shop wastage / ضیاع',
                shop: shop,
              ),
            ),
            expenseSection(
              context,
              s,
              date,
              dest: 'shop$shop',
              shop: shop,
              title: 'Shop Expenses / خرچے',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopMenuPage(
      showAppBar: false,
      milkSubtitle: 'Shop Milk / شاپ دودھ',
      dahiSubtitle: 'Yogurt / دہی',
      onMilk: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Shop Milk / شاپ دودھ')),
            body: AnimatedBuilder(
              animation: store,
              builder: (_, _) => milkPage(context),
            ),
          ),
        ),
      ),
      onDahi: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Yogurt / دہی')),
            body: AnimatedBuilder(
              animation: store,
              builder: (_, _) => dahiPage(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget milkPage(BuildContext context) {
    final s = store;
    final list = s
        .onDate(date)
        .where(
          (e) =>
              e.type == EType.shopSale ||
              e.type == EType.wastage ||
              (e.type == EType.expense && e.dest == 'shop1'),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        shopSection(context, 1),
        Wrap(
          spacing: 10,
          children: [
            SmallIconButton(
              icon: Icons.lock_clock,
              label: 'Day Close',
              urduLabel: 'دن بند',
              onTap: () => showDayClose(context, s, date),
            ),
          ],
        ),
        const SizedBox(height: 8),
        entryList(context, s, list),
      ],
    );
  }

  Widget dahiPage(BuildContext context) {
    final s = store;
    final list = s
        .onDate(date)
        .where((e) => e.type == EType.dahiSale || e.type == EType.dahiMade)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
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
                      'Yogurt (Dahi) / دہی',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: kGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                metricRow(
                  [
                    ('Made Today / آج بنی', fmtKg(s.dahiMade(date))),
                    ('Sold / بکی', fmtKg(s.dahiSoldQty(date))),
                    ('Remaining / بچی', fmtKg(s.dahiRemaining(date))),
                  ],
                  onTaps: [
                    () => showEntryDialog(
                      context,
                      s,
                      date,
                      type: EType.dahiMade,
                      title: 'Yogurt Made / دہی بنی',
                      askMilkUsed: true,
                      qtyLabel: 'Yogurt Made (kg) / دہی مقدار',
                    ),
                    () => showEntryDialog(
                      context,
                      s,
                      date,
                      type: EType.dahiSale,
                      title: 'Shop Yogurt Sale / دہی سیل',
                      shop: 1,
                      askRate: true,
                      qtyLabel: 'Yogurt Quantity (kg) / دہی مقدار',
                    ),
                    () => showEntryDialog(
                      context,
                      s,
                      date,
                      type: EType.dahiMade,
                      title: 'Yogurt Made / دہی بنی',
                      askMilkUsed: true,
                      qtyLabel: 'Yogurt Made (kg) / دہی مقدار',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                bigButton(
                  'Add Yogurt Made / دہی بنی شامل کریں',
                  Icons.icecream,
                  () => showEntryDialog(
                    context,
                    s,
                    date,
                    type: EType.dahiMade,
                    title: 'Yogurt Made / دہی بنی',
                    askMilkUsed: true,
                    qtyLabel: 'Yogurt Made (kg) / دہی مقدار',
                  ),
                ),
                bigButton(
                  'Add General Expense / عام خرچہ',
                  Icons.money_off,
                  () => showEntryDialog(
                    context,
                    s,
                    date,
                    type: EType.expense,
                    title: 'General Expense / عام خرچہ',
                    askAmount: true,
                    expenseDest: 'general',
                  ),
                ),
              ],
            ),
          ),
        ),
        Builder(
          builder: (_) {
            final batches = dahiBatches(
              s.entries.map((e) => ExtraEntry.fromMap(e.toJson())).toList(),
              DateTime.parse(date),
            ).where((b) => b.remainingKg > 0).toList();
            if (batches.isEmpty) return const SizedBox.shrink();
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Dahi Batch / Expiry',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: kGreen,
                      ),
                    ),
                    for (final b in batches)
                      Text(
                        '${b.madeDate} • ${fmtKg(b.remainingKg)} • expiry ${b.expiryDate} ${b.state.name}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: b.state.name == 'expired' ? Colors.red : kInk,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        entryList(context, s, list),
      ],
    );
  }
}

// ---------------- Khata tab ----------------

class KhataTab extends StatefulWidget {
  const KhataTab({super.key, required this.store, required this.date});
  final DairyStore store;
  final String date;
  @override
  State<KhataTab> createState() => _KhataTabState();
}

class _KhataTabState extends State<KhataTab> {
  DairyStore get store => widget.store;
  String get date => widget.date;
  String query = '';
  KhataFilter filter = KhataFilter.all;
  bool showArchived = false;

  void addCustomer(BuildContext context) {
    final nameCtl = TextEditingController();
    final phoneCtl = TextEditingController();
    final rateCtl = TextEditingController(
      text: store.defaultRate.toStringAsFixed(0),
    );
    final kgCtl = TextEditingController();
    final balCtl = TextEditingController(text: '0');
    String? error;
    String entryDate = date;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          final rate = parseNum(rateCtl.text) ?? 0;
          final kg = parseNum(kgCtl.text) ?? 0;
          return AlertDialog(
            title: const Text('New Customer / نیا کسٹمر'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EntryDateField(
                    date: entryDate,
                    onChanged: (d) => setSt(() => entryDate = d),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtl,
                    decoration: const InputDecoration(labelText: 'Name / نام'),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: phoneCtl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp Number / واٹس ایپ نمبر',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: rateCtl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Rate Rs/kg / ریٹ',
                    ),
                    onChanged: (_) => setSt(() {}),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final r in [160, 165, 170, 180])
                        ChoiceChip(
                          label: Text(
                            '$r',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          selected: rate == r.toDouble(),
                          onSelected: (_) => setSt(() => rateCtl.text = '$r'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: kgCtl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Daily Fixed Milk (kg) / روزانہ فکس دودھ',
                    ),
                    onChanged: (_) => setSt(() {}),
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
                      'Total Amount / کل رقم: ${fmtRs(kg * rate)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: kGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: balCtl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Previous Balance Rs / پچھلا بقایا',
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
                child: const Text('Cancel / منسوخ'),
              ),
              FilledButton(
                onPressed: () {
                  final r = parseNum(rateCtl.text);
                  final q = parseNum(kgCtl.text) ?? 0;
                  if (nameCtl.text.trim().isEmpty ||
                      r == null ||
                      r <= 0 ||
                      q < 0) {
                    setSt(
                      () => error = 'Enter name and correct rate / نام اور درست ریٹ لکھیں',
                    );
                    return;
                  }
                  final customer = Customer(
                    id: newId(),
                    name: nameCtl.text.trim(),
                    phone: phoneCtl.text.trim(),
                    rate: r,
                    openingBalance: parseNum(balCtl.text) ?? 0,
                    dailyQty: q,
                  );
                  if (store.isDuplicateCustomer(
                    name: customer.name,
                    phone: customer.phone,
                  )) {
                    setSt(
                      () => error = 'Duplicate customer / یہ کسٹمر پہلے سے ہے',
                    );
                    return;
                  }
                  store.addCustomer(customer);
                  if (q > 0) {
                    store.addEntry(
                      DairyEntry(
                        id: newId(),
                        date: entryDate,
                        type: EType.khataSale,
                        qty: q,
                        rate: r,
                        customerId: customer.id,
                      ),
                    );
                  }
                  Navigator.pop(ctx);
                },
                child: const Text('Add / شامل کریں'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = store;
    final summaries = filterKhata(
      customers: s.customers,
      entries: s.entries,
      today: date,
      query: query,
      filter: filter,
      includeArchived: showArchived,
    );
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
                'Total Due / کل بقایا',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              const Spacer(),
              Text(
                fmtRs(s.totalDues(date)),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search Name / Number — تلاش',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => query = v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final f in KhataFilter.values)
              ChoiceChip(
                label: Text(f.label),
                selected: filter == f,
                onSelected: (_) => setState(() => filter = f),
              ),
            SmallIconButton(
              icon: Icons.person_add,
              label: 'New Customer',
              urduLabel: 'نیا کسٹمر',
              onTap: () => addCustomer(context),
            ),
            SmallIconButton(
              icon: Icons.table_chart,
              label: 'Excel CSV',
              urduLabel: 'ایکسل',
              onTap: () => shareExport(context, customersExportFile(s)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (summaries.isEmpty) const Text('No customer / کوئی کسٹمر نہیں'),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.82,
          ),
          itemCount: summaries.length,
          itemBuilder: (_, i) {
            final sum = summaries[i];
            final c = sum.customer;
            return KhataBox(
              summary: sum,
              motionIndex: i,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      CustomerPage(store: s, customer: c, date: date),
                ),
              ),
              onAddMilk: () {
                final yesterday = dateKey(
                  DateTime.parse(date).subtract(const Duration(days: 1)),
                );
                final kal = s.entries
                    .where(
                      (e) =>
                          e.customerId == c.id &&
                          e.type == EType.khataSale &&
                          e.date == yesterday,
                    )
                    .fold(0.0, (a, e) => a + e.qty);
                showEntryDialog(
                  context,
                  s,
                  date,
                  type: EType.khataSale,
                  title: 'Milk for ${c.name} / دودھ',
                  customerId: c.id,
                  askRate: true,
                  askSession: true,
                  initialQty: kal > 0 ? kal : c.dailyQty,
                );
              },
              onReceivePayment: () => showEntryDialog(
                context,
                s,
                date,
                type: EType.payment,
                title: '${c.name} payment',
                customerId: c.id,
                askAmount: true,
              ),
              onWhatsApp: c.phone.isEmpty
                  ? null
                  : () => openWhatsApp(
                      c.phone,
                      khataReminderText(
                        customer: c,
                        balance: sum.balance,
                        udhaarDays: sum.udhaarDays,
                      ),
                    ),
            );
          },
        ),
      ],
    );
  }
}

void editCustomerDialog(BuildContext context, DairyStore s, Customer c) {
  final name = TextEditingController(text: c.name);
  final phone = TextEditingController(text: c.phone);
  final rate = TextEditingController(text: c.rate.toStringAsFixed(0));
  final bal = TextEditingController(text: c.openingBalance.toStringAsFixed(0));
  final daily = TextEditingController(text: c.dailyQty.toStringAsFixed(1));
  String? error;
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) => AlertDialog(
        title: const Text('Edit Customer / کسٹمر ترمیم'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Name / نام'),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'WhatsApp / واٹس ایپ',
                ),
              ),
              TextField(
                controller: rate,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Rate Rs/kg / ریٹ',
                ),
              ),
              TextField(
                controller: bal,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Opening Balance / پچھلا بقایا',
                ),
              ),
              TextField(
                controller: daily,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Daily Fixed kg / روزانہ فکس',
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w700,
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
              final r = parseNum(rate.text);
              if (name.text.trim().isEmpty || r == null || r <= 0) {
                setSt(() => error = 'Name aur rate theek likhein');
                return;
              }
              if (s.isDuplicateCustomer(
                name: name.text.trim(),
                phone: phone.text.trim(),
                excludeId: c.id,
              )) {
                setSt(() => error = 'Duplicate customer / یہ کسٹمر پہلے سے ہے');
                return;
              }
              s.updateCustomer(
                c.copyWith(
                  name: name.text.trim(),
                  phone: phone.text.trim(),
                  rate: r,
                  openingBalance: parseNum(bal.text) ?? 0,
                  dailyQty: parseNum(daily.text) ?? 0,
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Save / محفوظ'),
          ),
        ],
      ),
    ),
  );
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
        final cust = s.customerById(customer.id) ?? customer;
        final hisaab = dateWiseHisaab(customer: cust, entries: s.entries);
        return Scaffold(
          appBar: AppBar(title: Text(cust.name)),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Milk / کل دودھ: '
                        '${fmtKg(s.customerTotalMilk(cust.id, date))}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: kGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Rate / ریٹ: Rs ${cust.rate.toStringAsFixed(0)}/kg',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Total Amount / کل رقم: '
                        '${fmtRs(s.customerTotalAmount(cust.id, date))}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Paid / وصول: '
                        '${fmtRs(s.customerTotalPaid(cust.id, date))}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Balance Due / بقایا: '
                        '${fmtRs(s.customerBalance(cust.id, date))}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  SmallIconButton(
                    icon: Icons.local_drink,
                    label: '+ Milk',
                    urduLabel: 'دودھ دیا',
                    onTap: () => showEntryDialog(
                      context,
                      s,
                      date,
                      type: EType.khataSale,
                      title: 'Milk for ${cust.name} / دودھ',
                      customerId: cust.id,
                      askRate: true,
                      askSession: true,
                      initialQty: cust.dailyQty,
                    ),
                  ),
                  SmallIconButton(
                    icon: Icons.icecream,
                    label: '+ Yogurt',
                    urduLabel: 'دہی دی',
                    onTap: () => showEntryDialog(
                      context,
                      s,
                      date,
                      type: EType.dahiSale,
                      title: 'Yogurt for ${cust.name} / دہی',
                      customerId: cust.id,
                      askRate: true,
                      qtyLabel: 'Yogurt Quantity (kg) / دہی مقدار',
                    ),
                  ),
                  SmallIconButton(
                    icon: Icons.payments,
                    label: 'Rs Payment',
                    urduLabel: 'ادائیگی وصول',
                    onTap: () => showEntryDialog(
                      context,
                      s,
                      date,
                      type: EType.payment,
                      title: '${cust.name} payment',
                      customerId: cust.id,
                      askAmount: true,
                    ),
                  ),
                  SmallIconButton(
                    icon: Icons.edit,
                    label: 'Edit',
                    urduLabel: 'ترمیم',
                    onTap: () => editCustomerDialog(context, s, cust),
                  ),
                  SmallIconButton(
                    icon: cust.archived ? Icons.unarchive : Icons.archive,
                    label: cust.archived ? 'Unarchive' : 'Archive',
                    urduLabel: 'محفوظ',
                    onTap: () =>
                        s.archiveCustomer(cust.id, archived: !cust.archived),
                  ),
                  SmallIconButton(
                    icon: cust.paused ? Icons.play_circle : Icons.pause_circle,
                    label: cust.paused ? 'Resume' : 'Pause',
                    urduLabel: 'چھٹی',
                    onTap: () =>
                        s.updateCustomer(cust.copyWith(paused: !cust.paused)),
                  ),
                  if (cust.phone.isNotEmpty) ...[
                    SmallIconButton(
                      icon: Icons.receipt_long,
                      label: 'Statement',
                      urduLabel: 'حساب واٹس ایپ',
                      onTap: () => openWhatsApp(
                        cust.phone,
                        customerStatementText(
                          customer: cust,
                          entries: s.entries,
                        ),
                      ),
                    ),
                    SmallIconButton(
                      icon: Icons.notifications,
                      label: 'Reminder',
                      urduLabel: 'یاد دہانی',
                      onTap: () {
                        final sum = summarizeCustomer(
                          cust,
                          s.entries,
                          upToDate: date,
                        );
                        openWhatsApp(
                          cust.phone,
                          khataReminderText(
                            customer: cust,
                            balance: sum.balance,
                            udhaarDays: sum.udhaarDays,
                          ),
                        );
                      },
                    ),
                    SmallIconButton(
                      icon: Icons.share,
                      label: 'Share File',
                      urduLabel: 'فائل بھیجیں',
                      onTap: () =>
                          shareExport(context, customerStatementFile(s, cust)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              for (final (i, h) in hisaab.indexed)
                DateHisaabBox(
                  hisaab: h,
                  motionIndex: i,
                  onMilkTap: h.milkEntries.isEmpty
                      ? null
                      : () => editEntry(context, s, h.milkEntries.first),
                  onDahiTap: h.dahiEntries.isEmpty
                      ? null
                      : () => editEntry(context, s, h.dahiEntries.first),
                  onPaymentTap: h.paymentEntries.isEmpty
                      ? null
                      : () => editEntry(context, s, h.paymentEntries.first),
                  onTap: () {
                    final all = [
                      ...h.milkEntries,
                      ...h.dahiEntries,
                      ...h.paymentEntries,
                    ];
                    if (all.isNotEmpty) editEntry(context, s, all.first);
                  },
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
        const SnackBar(
          content: Text('JPG failed, send text report / JPG نہیں بنا'),
        ),
      );
    }
  }

  Future<void> shareJpg() async {
    final origin = shareOriginOf(context);
    try {
      final file = await makeJpgFile();
      if (file == null) return jpgError();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/jpeg')],
          text: 'Mughal Dairy Milk daily report ${widget.date}',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      jpgError();
    }
  }

  /// Ek click: JPG seedha report number ki WhatsApp chat mein attach ho jaye.
  Future<void> sendJpgWhatsApp() async {
    final origin = shareOriginOf(context);
    try {
      final file = await makeJpgFile();
      if (file == null) return jpgError();
      // iPhone par direct WhatsApp channel nahi, share sheet khulegi.
      const channel = MethodChannel('mughal_dairy/whatsapp');
      final ok = !Platform.isAndroid
          ? false
          : await channel.invokeMethod<bool>('sendImage', {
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
            sharePositionOrigin: origin,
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
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            SmallIconButton(
              icon: Icons.chat,
              label: 'WhatsApp Text',
              urduLabel: 'رپورٹ متن',
              onTap: () =>
                  openWhatsApp(widget.store.reportWhatsappNumber, text),
            ),
            SmallIconButton(
              icon: Icons.image,
              label: 'WhatsApp JPG',
              urduLabel: 'رپورٹ تصویر',
              onTap: () => sendJpgWhatsApp(),
            ),
            SmallIconButton(
              icon: Icons.share,
              label: 'Share JPG',
              urduLabel: 'شیئر',
              onTap: () => shareJpg(),
            ),
            SmallIconButton(
              icon: Icons.share,
              label: 'Share Text',
              urduLabel: 'متن شیئر',
              onTap: () => SharePlus.instance.share(
                ShareParams(
                  text: text,
                  sharePositionOrigin: shareOriginOf(context),
                ),
              ),
            ),
            SmallIconButton(
              icon: Icons.copy,
              label: 'Copy',
              urduLabel: 'کاپی',
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Report copied / رپورٹ کاپی ہو گئی'),
                    ),
                  );
                }
              },
            ),
            SmallIconButton(
              icon: Icons.table_chart,
              label: 'Excel CSV',
              urduLabel: 'ایکسل',
              onTap: () =>
                  shareExport(context, entriesExportFile(widget.store)),
            ),
            SmallIconButton(
              icon: Icons.cloud_upload,
              label: 'Drive Backup',
              urduLabel: 'ڈرائیو بیک اپ',
              onTap: () async {
                final ok = await DriveSync.enableMidnightBackup(widget.store);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Drive backup ON / ڈرائیو بیک اپ آن'
                            : (DriveSync.statusNotifier.value?.labelEnUr ??
                                  'Drive connect nahi hua'),
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}
