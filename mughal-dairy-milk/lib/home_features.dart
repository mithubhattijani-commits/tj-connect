import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'motion.dart';
import 'store.dart';

// v1.0.7 home widgets. Coordinator main.dart mein integrate karega;
// yahan sirf callbacks hain, koi store/state access nahi (missSessions
// ke ilawa, woh bhi pure hai). Colors main.dart wale hi hain
// (dark green + gold), main.dart import nahi kiya taake circular na ho.
const _green = Color(0xFF0B3D22);
const _greenDeep = Color(0xFF062B17);
const _gold = Color(0xFFC9A227);
const _goldSoft = Color(0xFFF3E9C8);
const _bg = Color(0xFFF6F4EC);
const _ink = Color(0xFF17211A);
const _muted = Color(0xFF5B6B5F);
const _border = Color(0xFFE3DFCE);
const _warnBg = Color(0xFFFFF3CD);
const _warnInk = Color(0xFF7A5B00);
const _red = Color(0xFFB3261E);

String _kg(double v) =>
    '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1)} kg';
String _rs(double v) => 'Rs ${v.toStringAsFixed(0)}';

// ---------------------------------------------------------------------------
// Session miss helper (pure)
// ---------------------------------------------------------------------------

/// Session keys, order fixed: subah, dopahar, shaam.
const kSessions = ['subah', 'dopahar', 'shaam'];

/// English first, Urdu second label har session ka.
const kSessionLabels = {
  'subah': 'Morning / صبح',
  'dopahar': 'Afternoon / دوپہر',
  'shaam': 'Evening / شام',
};

/// Aaj ke din session kis ghante (24h) ke baad "miss" gina jaye:
/// subah 11 baje tak, dopahar 4 baje tak, shaam 9 baje tak entry aa jani
/// chahiye; us ke baad banner mein dikhega.
const kSessionDueHour = {'subah': 11, 'dopahar': 16, 'shaam': 21};

/// [date] (yyyy-MM-dd) ke woh sessions jin ki doodh entry miss hai.
///
/// Session "ho gaya" tab gina jata hai jab us date+session par
/// farm milk ya chiller IN entry mojood ho (doodh aane wali entry).
/// Sirf chiller OUT / sale se session complete nahi gina jata.
///
/// - [date] aaj se pehle ki ho to teeno sessions due hain.
/// - [date] aane wali ho to kuch miss nahi.
/// - [date] aaj ki ho to [nowHour] (0-23) par [kSessionDueHour] lagta hai.
///
/// [today] sirf test ke liye hai; default asal aaj ki date hai.
List<String> missSessions(
  List<DairyEntry> entries,
  String date,
  int nowHour, {
  String? today,
}) {
  final t = today ?? dateKey(DateTime.now());
  if (date.compareTo(t) > 0) return const [];
  final done = <String>{
    for (final e in entries)
      if (e.date == date &&
          e.session != null &&
          (e.type == EType.farm || e.type == EType.chillerIn))
        e.session!,
  };
  final pastDay = date.compareTo(t) < 0;
  return [
    for (final s in kSessions)
      if (!done.contains(s) && (pastDay || nowHour >= kSessionDueHour[s]!)) s,
  ];
}

// ---------------------------------------------------------------------------
// SmallIconButton: chhota icon box + chhota label, tap target kam az kam 48px
// ---------------------------------------------------------------------------

class SmallIconButton extends StatelessWidget {
  const SmallIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.urduLabel,
    required this.onTap,
    this.color = _green,
    this.badge,
  });

  final IconData icon;

  /// English label (pehle), masalan 'WhatsApp'.
  final String label;

  /// Urdu label (doosra, chhota), masalan 'واٹس ایپ'. Optional.
  final String? urduLabel;
  final VoidCallback? onTap;
  final Color color;

  /// Chhota sa count/dot badge icon ke kone par, masalan '3'. Optional.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: urduLabel == null ? label : '$label $urduLabel',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          // Tap target kabhi 48px se chhota nahi, label lamba ho to barh jaye.
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: enabled ? _goldSoft : _bg,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: enabled
                              ? _gold.withValues(alpha: 0.65)
                              : _border,
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: 23,
                        color: enabled ? color : _muted,
                      ),
                    ),
                    if (badge != null && badge!.isNotEmpty)
                      Positioned(
                        top: -5,
                        right: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: _red,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: enabled ? _ink : _muted,
                  ),
                ),
                if (urduLabel != null)
                  Text(
                    urduLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DashboardStrip: aaj ka khulasa ek dark green card mein
// ---------------------------------------------------------------------------

class DashboardStrip extends StatelessWidget {
  const DashboardStrip({
    super.key,
    required this.milkKg,
    required this.saleRs,
    required this.cashRs,
    required this.totalDueRs,
    required this.chillerKg,
    this.syncStatus,
    this.backupStatus,
    this.onTapMilk,
    this.onTapSale,
    this.onTapCash,
    this.onTapDue,
    this.onTapChiller,
    this.onTapSync,
    this.onTapBackup,
  });

  /// Aaj ka doodh (farm/chiller in, coordinator jo bheje).
  final double milkKg;

  /// Aaj ki kul sale Rs.
  final double saleRs;

  /// Aaj cash wasool Rs.
  final double cashRs;

  /// Kul baqaya (total dues) Rs.
  final double totalDueRs;

  /// Chiller balance kg.
  final double chillerKg;

  /// Chhoti status line, masalan 'Synced 2:30 PM' / 'Sync pending'.
  /// Null ho to status row nahi dikhti.
  final String? syncStatus;

  /// Chhoti status line, masalan 'Drive backup: today' / 'Backup pending'.
  final String? backupStatus;

  final VoidCallback? onTapMilk;
  final VoidCallback? onTapSale;
  final VoidCallback? onTapCash;
  final VoidCallback? onTapDue;
  final VoidCallback? onTapChiller;
  final VoidCallback? onTapSync;
  final VoidCallback? onTapBackup;

  Widget _metric(
    String value,
    String en,
    String ur,
    VoidCallback? onTap,
    int index,
  ) => Expanded(
    child: MotionIn(
      index: index,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedValue(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                en,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _goldSoft,
                ),
              ),
              Text(
                ur,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _statusChip(IconData icon, String text, VoidCallback? onTap) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _gold.withValues(alpha: 0.45)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 14, color: _goldSoft),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hasStatus = syncStatus != null || backupStatus != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_green, _greenDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withValues(alpha: 0.55)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _metric(_kg(milkKg), 'Milk Today', 'آج دودھ', onTapMilk, 0),
              _metric(_rs(saleRs), 'Sale Today', 'آج سیل', onTapSale, 1),
              _metric(_rs(cashRs), 'Cash Received', 'کیش وصول', onTapCash, 2),
            ],
          ),
          Divider(color: _gold.withValues(alpha: 0.35), height: 14),
          Row(
            children: [
              _metric(_rs(totalDueRs), 'Total Due', 'کل بقایا', onTapDue, 3),
              _metric(
                _kg(chillerKg),
                'Chiller Balance',
                'چلر بیلنس',
                onTapChiller,
                4,
              ),
            ],
          ),
          if (hasStatus) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (syncStatus != null)
                  _statusChip(Icons.sync, syncStatus!, onTapSync),
                if (syncStatus != null && backupStatus != null)
                  const SizedBox(width: 8),
                if (backupStatus != null)
                  _statusChip(Icons.cloud_done, backupStatus!, onTapBackup),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// FarmMenuPage / ShopMenuPage: bare boxes upar-neeche, har box apna page
// ---------------------------------------------------------------------------

class _BigMenuBox extends StatelessWidget {
  const _BigMenuBox({
    required this.icon,
    required this.titleEn,
    required this.titleUr,
    this.subtitle,
    required this.onTap,
    required this.index,
  });

  final IconData icon;
  final String titleEn;
  final String titleUr;

  /// Masalan 'Stock: 240 kg' ya 'Balance: 85 kg'. Optional.
  final String? subtitle;
  final VoidCallback? onTap;
  final int index;

  @override
  Widget build(BuildContext context) => MotionIn(
    index: index,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_green, _greenDeep],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _gold.withValues(alpha: 0.55)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Row(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: _goldSoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _gold),
                  ),
                  child: Icon(icon, size: 34, color: _green),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        titleEn,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        titleUr,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _goldSoft,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 30, color: _goldSoft),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _menuScaffold({
  required String title,
  required bool showAppBar,
  required List<Widget> boxes,
}) {
  final body = Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      children: [
        for (var i = 0; i < boxes.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Expanded(child: boxes[i]),
        ],
      ],
    ),
  );
  if (!showAppBar) return body;
  return Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      backgroundColor: _green,
      foregroundColor: Colors.white,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
    ),
    body: body,
  );
}

/// Farm dabane par: teen bare boxes upar-neeche — Wanda, Staff, Chiller.
/// Har box ka apna page coordinator callback se kholega.
class FarmMenuPage extends StatelessWidget {
  const FarmMenuPage({
    super.key,
    required this.onWanda,
    required this.onStaff,
    required this.onChiller,
    this.wandaSubtitle,
    this.staffSubtitle,
    this.chillerSubtitle,
    this.showAppBar = true,
  });

  final VoidCallback? onWanda;
  final VoidCallback? onStaff;
  final VoidCallback? onChiller;
  final String? wandaSubtitle;
  final String? staffSubtitle;
  final String? chillerSubtitle;

  /// Tab ke andar embed karna ho to false kar dein.
  final bool showAppBar;

  @override
  Widget build(BuildContext context) => _menuScaffold(
    title: 'Farm / فارم',
    showAppBar: showAppBar,
    boxes: [
      _BigMenuBox(
        icon: Icons.grass,
        titleEn: 'Wanda',
        titleUr: 'ونڈا',
        subtitle: wandaSubtitle,
        onTap: onWanda,
        index: 0,
      ),
      _BigMenuBox(
        icon: Icons.groups,
        titleEn: 'Staff',
        titleUr: 'اسٹاف',
        subtitle: staffSubtitle,
        onTap: onStaff,
        index: 1,
      ),
      _BigMenuBox(
        icon: Icons.ac_unit,
        titleEn: 'Chiller',
        titleUr: 'چلر',
        subtitle: chillerSubtitle,
        onTap: onChiller,
        index: 2,
      ),
    ],
  );
}

/// Shop dabane par: do bare boxes upar-neeche — Milk, Dahi (sirf ek shop).
class ShopMenuPage extends StatelessWidget {
  const ShopMenuPage({
    super.key,
    required this.onMilk,
    required this.onDahi,
    this.milkSubtitle,
    this.dahiSubtitle,
    this.showAppBar = true,
  });

  final VoidCallback? onMilk;
  final VoidCallback? onDahi;
  final String? milkSubtitle;
  final String? dahiSubtitle;

  /// Tab ke andar embed karna ho to false kar dein.
  final bool showAppBar;

  @override
  Widget build(BuildContext context) => _menuScaffold(
    title: 'Shop / شاپ',
    showAppBar: showAppBar,
    boxes: [
      _BigMenuBox(
        icon: Icons.local_drink,
        titleEn: 'Milk',
        titleUr: 'دودھ',
        subtitle: milkSubtitle,
        onTap: onMilk,
        index: 0,
      ),
      _BigMenuBox(
        icon: Icons.icecream,
        titleEn: 'Yogurt',
        titleUr: 'دہی',
        subtitle: dahiSubtitle,
        onTap: onDahi,
        index: 1,
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// EntryMissBanner: miss sessions ki warning, chip dabane par entry khule
// ---------------------------------------------------------------------------

class EntryMissBanner extends StatelessWidget {
  const EntryMissBanner({super.key, required this.missed, this.onTapSession});

  /// missSessions() ka result, masalan ['subah', 'shaam'].
  /// Khaali ho to banner bilkul nahi dikhta.
  final List<String> missed;

  /// Chip dabane par woh session milta hai ('subah'/'dopahar'/'shaam'),
  /// coordinator us session ki entry dialog khole.
  final ValueChanged<String>? onTapSession;

  @override
  Widget build(BuildContext context) {
    if (missed.isEmpty) return const SizedBox.shrink();
    return MotionIn(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: _warnBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _gold),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.warning_amber, size: 20, color: _warnInk),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Entry Missing / انٹری رہ گئی',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: _warnInk,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in missed)
                  InkWell(
                    onTap: onTapSession == null ? null : () => onTapSession!(s),
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: _gold),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.add, size: 18, color: _green),
                          const SizedBox(width: 4),
                          Text(
                            kSessionLabels[s] ?? s,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: _green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DayCloseCard: expected cash vs asal cash, farq live
// ---------------------------------------------------------------------------

/// Save par: asal cash, farq (asal - expected), wajah note.
typedef DayCloseSave = void Function(
  double actualCash,
  double difference,
  String note,
);

class DayCloseCard extends StatefulWidget {
  const DayCloseCard({
    super.key,
    required this.expectedCash,
    required this.onSave,
    this.initialActual,
    this.initialNote = '',
    this.alreadyClosed = false,
  });

  /// System ke hisaab se hona chahiye cash (extra_features logic se).
  final double expectedCash;

  /// Null ho to Save button band (disabled).
  final DayCloseSave? onSave;

  /// Pehle se close ho chuka ho to asal cash bhara dikhe (edit ke liye).
  final double? initialActual;
  final String initialNote;

  /// True ho to title ke saath 'Closed / بند ہو گیا' chip dikhe.
  final bool alreadyClosed;

  @override
  State<DayCloseCard> createState() => _DayCloseCardState();
}

class _DayCloseCardState extends State<DayCloseCard> {
  late final _actualCtl = TextEditingController(
    text: widget.initialActual == null
        ? ''
        : widget.initialActual!.toStringAsFixed(0),
  );
  late final _noteCtl = TextEditingController(text: widget.initialNote);

  @override
  void dispose() {
    _actualCtl.dispose();
    _noteCtl.dispose();
    super.dispose();
  }

  double? get _actual =>
      double.tryParse(_actualCtl.text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final actual = _actual;
    final diff = actual == null ? null : actual - widget.expectedCash;
    final diffColor = diff == null || diff == 0
        ? _green
        : (diff < 0 ? _red : _warnInk);
    final diffText = diff == null
        ? '—'
        : (diff == 0
              ? 'Rs 0 (Exact / پورا)'
              : '${diff > 0 ? '+' : '-'}${_rs(diff.abs())}');
    return MotionIn(
      child: Card(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.lock_clock, size: 22, color: _green),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Day Close / دن بند',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _green,
                      ),
                    ),
                  ),
                  if (widget.alreadyClosed)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _goldSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _gold),
                      ),
                      child: const Text(
                        'Closed / بند ہو گیا',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: _green,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Expected Cash / ہونا چاہیے',
                          style: TextStyle(fontSize: 12, color: _muted),
                        ),
                        AnimatedValue(
                          _rs(widget.expectedCash),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Difference / فرق',
                          style: TextStyle(fontSize: 12, color: _muted),
                        ),
                        AnimatedValue(
                          diffText,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: diffColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _actualCtl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
                decoration: const InputDecoration(
                  labelText: 'Actual Cash / اصل کیش (Rs)',
                  prefixIcon: Icon(Icons.payments, color: _green),
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _noteCtl,
                decoration: InputDecoration(
                  labelText: diff != null && diff != 0
                      ? 'Reason for Difference / فرق کی وجہ'
                      : 'Note / نوٹ (optional)',
                  prefixIcon: const Icon(Icons.note_alt, color: _green),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: (actual == null || widget.onSave == null)
                      ? null
                      : () => widget.onSave!(
                          actual,
                          actual - widget.expectedCash,
                          _noteCtl.text.trim(),
                        ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _green,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.check_circle),
                  label: const Text(
                    'Save Day Close / دن بند محفوظ کریں',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
