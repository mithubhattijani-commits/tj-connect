import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

// Voice assistant UI: chhota floating mic button + Google Assistant style
// popup bottom sheet. Ye file sirf UI hai — recording, transcription aur
// parsing parent (main) karta hai callbacks ke zariye, aur state
// [AssistantUiController] se chalata hai.
//
// Istemaal:
//   final assistant = AssistantUiController();
//   // Scaffold ke Stack / floatingActionButton mein:
//   AssistantMicButton(
//     controller: assistant,
//     onStartRecord: () async { /* mic shuru; controller.setRecording() */ },
//     onStopRecord: () async {
//       assistant.setTranscribing();
//       final text = await transcribe();
//       assistant.showConfirmation(transcript: text, summary: parsedSummary);
//     },
//     onTextSubmit: (text) { /* typed text parse karke showConfirmation */ },
//     onConfirm: (transcript) { /* entry save karo */ },
//     onCancel: () {},
//   )
//
// Har label English pehle, Urdu (Roman) doosra.

const _kGreen = Color(0xFF0B3D22);
const _kGreenDeep = Color(0xFF062B17);
const _kGold = Color(0xFFC9A227);
const _kGoldSoft = Color(0xFFF3E9C8);
const _kBg = Color(0xFFF6F4EC);
const _kInk = Color(0xFF17211A);
const _kMuted = Color(0xFF5B6B5F);
const _kBorder = Color(0xFFE3DFCE);
const _kRed = Color(0xFFC0392B);

enum AssistantState { idle, recording, transcribing, confirmation }

typedef AssistantAction = FutureOr<void> Function();
typedef AssistantTextAction = FutureOr<void> Function(String text);

/// Sheet ki state parent chalata hai is controller se.
class AssistantUiController extends ChangeNotifier {
  AssistantState _state = AssistantState.idle;
  String _transcript = '';
  String _summary = '';
  String? _error;
  bool canConfirm = true;

  AssistantState get state => _state;
  String get transcript => _transcript;
  String get summary => _summary;
  String? get error => _error;
  bool get isRecording => _state == AssistantState.recording;

  void setIdle({String? error}) {
    _state = AssistantState.idle;
    _error = error;
    notifyListeners();
  }

  void setRecording() {
    _state = AssistantState.recording;
    _error = null;
    notifyListeners();
  }

  void setTranscribing() {
    _state = AssistantState.transcribing;
    _error = null;
    notifyListeners();
  }

  /// Transcript + parsed summary dikha kar Confirm/Cancel maango.
  /// [summary] khaali ho to sirf transcript dikhega.
  void showConfirmation({required String transcript, String summary = '', bool canConfirm = true}) {
    this.canConfirm = canConfirm;
    _state = AssistantState.confirmation;
    _transcript = transcript.trim();
    _summary = summary.trim();
    _error = null;
    notifyListeners();
  }

  void setError(String message) {
    _state = AssistantState.idle;
    _error = message;
    notifyListeners();
  }

  void reset() {
    _state = AssistantState.idle;
    _transcript = '';
    _summary = '';
    _error = null;
    notifyListeners();
  }
}

/// Chhota floating mic button. Tap par assistant sheet khulti hai aur
/// (default) recording khud shuru ho jati hai, Google Assistant ki tarah.
class AssistantMicButton extends StatelessWidget {
  const AssistantMicButton({
    super.key,
    required this.controller,
    required this.onStartRecord,
    required this.onStopRecord,
    required this.onConfirm,
    required this.onCancel,
    this.onTextSubmit,
    this.autoStart = true,
    this.size = 52,
  });

  final AssistantUiController controller;
  final AssistantAction onStartRecord;
  final AssistantAction onStopRecord;

  /// Confirm par final transcript milta hai (user ne edit kiya ho to wohi).
  final AssistantTextAction onConfirm;
  final AssistantAction onCancel;

  /// Text fallback: typed text parse karne ke liye. Na diya jaye to typed
  /// text seedha [onConfirm] ko chala jata hai.
  final AssistantTextAction? onTextSubmit;

  /// Sheet khulte hi recording shuru kar do.
  final bool autoStart;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final recording = controller.isRecording;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => showAssistantSheet(
              context,
              controller: controller,
              onStartRecord: onStartRecord,
              onStopRecord: onStopRecord,
              onConfirm: onConfirm,
              onCancel: onCancel,
              onTextSubmit: onTextSubmit,
              autoStart: autoStart,
            ),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_kGreen, _kGreenDeep],
                ),
                border: Border.all(color: recording ? _kRed : _kGold, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                recording ? Icons.mic : Icons.mic_none,
                color: Colors.white,
                size: size * 0.5,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Assistant bottom sheet kholo (mic button ke baghair bhi istemaal ho sakti hai).
Future<void> showAssistantSheet(
  BuildContext context, {
  required AssistantUiController controller,
  required AssistantAction onStartRecord,
  required AssistantAction onStopRecord,
  required AssistantTextAction onConfirm,
  required AssistantAction onCancel,
  AssistantTextAction? onTextSubmit,
  bool autoStart = true,
}) {
  if (controller.state != AssistantState.idle) controller.reset();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AssistantSheet(
      controller: controller,
      onStartRecord: onStartRecord,
      onStopRecord: onStopRecord,
      onConfirm: onConfirm,
      onCancel: onCancel,
      onTextSubmit: onTextSubmit,
      autoStart: autoStart,
    ),
  );
}

/// Popup bottom sheet: idle / recording / transcribing / confirmation.
class AssistantSheet extends StatefulWidget {
  const AssistantSheet({
    super.key,
    required this.controller,
    required this.onStartRecord,
    required this.onStopRecord,
    required this.onConfirm,
    required this.onCancel,
    this.onTextSubmit,
    this.autoStart = true,
  });

  final AssistantUiController controller;
  final AssistantAction onStartRecord;
  final AssistantAction onStopRecord;
  final AssistantTextAction onConfirm;
  final AssistantAction onCancel;
  final AssistantTextAction? onTextSubmit;
  final bool autoStart;

  @override
  State<AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<AssistantSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  final TextEditingController _text = TextEditingController();
  bool _finished = false;
  String _syncedTranscript = '';

  AssistantUiController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
    _c.addListener(_onController);
    if (widget.autoStart && _c.state == AssistantState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onController);
    _pulse.dispose();
    _text.dispose();
    super.dispose();
  }

  void _onController() {
    if (!mounted) return;
    // Confirmation aate hi transcript text field mein bhar do taake user
    // ghalti theek karke confirm kar sake.
    if (_c.state == AssistantState.confirmation &&
        _c.transcript != _syncedTranscript) {
      _syncedTranscript = _c.transcript;
      _text.text = _c.transcript;
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    }
    setState(() {});
  }

  Future<void> _start() async {
    _c.setRecording();
    await widget.onStartRecord();
  }

  Future<void> _stop() async {
    await widget.onStopRecord();
  }

  void _finish() {
    _finished = true;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirm() async {
    final typed = _text.text.trim();
    final value = typed.isNotEmpty ? typed : _c.transcript;
    // Edit kiya ho ya entry adhoori ho to pehle nayi summary dikhao,
    // seedha save kabhi nahi.
    if (!_c.canConfirm || value != _c.transcript) {
      if (widget.onTextSubmit != null) {
        _c.setTranscribing();
        await widget.onTextSubmit!(value);
        return;
      }
    }
    _finish();
    await widget.onConfirm(value);
    _c.reset();
  }

  Future<void> _cancel() async {
    _finish();
    await widget.onCancel();
    _c.reset();
  }

  Future<void> _submitText() async {
    final typed = _text.text.trim();
    if (typed.isEmpty) return;
    FocusScope.of(context).unfocus();
    if (widget.onTextSubmit != null) {
      _c.setTranscribing();
      await widget.onTextSubmit!(typed);
    } else {
      _finish();
      await widget.onConfirm(typed);
      _c.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        // Swipe / bahir tap se band ho to cancel samjho (confirm par nahi).
        if (didPop && !_finished) {
          _finished = true;
          final wasRecording = _c.isRecording;
          () async {
            if (wasRecording) await widget.onStopRecord();
            await widget.onCancel();
            _c.reset();
          }();
        }
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: _kBorder,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: _kGold, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Jaani • جانی',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _kGreen,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _cancel,
                      icon: const Icon(Icons.close, color: _kMuted),
                      tooltip: 'Close • Band karein',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _body(),
                const SizedBox(height: 16),
                _textFallback(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    switch (_c.state) {
      case AssistantState.idle:
        return Column(
          children: [
            _micCircle(active: false, onTap: _start),
            const SizedBox(height: 14),
            const Text(
              'Jaani sun raha hai • جانی سن رہا ہے',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _kInk,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Misal: "Jaani, shop 1 subah 20 kilo doodh aaya"\n'
              '"جانی، دکان ۱ صبح ۲۰ کلو دودھ آیا"',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _kMuted, height: 1.4),
            ),
            if (_c.error != null) ...[
              const SizedBox(height: 10),
              _errorBox(_c.error!),
            ],
          ],
        );
      case AssistantState.recording:
        return Column(
          children: [
            _micCircle(active: true, onTap: _stop),
            const SizedBox(height: 14),
            _waveBars(),
            const SizedBox(height: 10),
            const Text(
              'Jaani listening… • جانی سن رہا ہے…',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _kInk,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _stop,
              style: FilledButton.styleFrom(
                backgroundColor: _kRed,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              icon: const Icon(Icons.stop),
              label: const Text('Stop • Rokein'),
            ),
          ],
        );
      case AssistantState.transcribing:
        return const Column(
          children: [
            SizedBox(height: 18),
            CircularProgressIndicator(color: _kGreen),
            SizedBox(height: 16),
            Text(
              'Jaani understanding… • جانی سمجھ رہا ہے…',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _kInk,
              ),
            ),
            SizedBox(height: 18),
          ],
        );
      case AssistantState.confirmation:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Is this correct? • Kya ye theek hai?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _kInk,
              ),
            ),
            const SizedBox(height: 12),
            if (_c.transcript.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _kBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.format_quote, color: _kGold, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _c.transcript,
                        style: const TextStyle(
                          fontSize: 15,
                          color: _kInk,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_c.summary.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kGoldSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _kGold),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: _kGreen,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _c.summary,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _kGreen,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _cancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kRed,
                      side: const BorderSide(color: _kRed),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    icon: const Icon(Icons.close),
                    label: const Text('Cancel • Mansookh'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _confirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: _kGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    icon: const Icon(Icons.check),
                    label: const Text('Confirm • Theek hai'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _start,
              style: TextButton.styleFrom(foregroundColor: _kMuted),
              icon: const Icon(Icons.mic_none, size: 18),
              label: const Text('Speak again • Dobara bolen'),
            ),
          ],
        );
    }
  }

  Widget _micCircle({required bool active, required VoidCallback onTap}) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = _pulse.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            if (active)
              Container(
                width: 92 + 26 * t,
                height: 92 + 26 * t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _kRed.withValues(alpha: 0.16 * (1 - t)),
                ),
              ),
            child!,
          ],
        );
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: active
                    ? const [_kRed, Color(0xFF922B21)]
                    : const [_kGreen, _kGreenDeep],
              ),
              border: Border.all(color: _kGold, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(Icons.mic, color: Colors.white, size: 40),
          ),
        ),
      ),
    );
  }

  Widget _waveBars() {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 5; i++) ...[
              Container(
                width: 5,
                height:
                    10 +
                    16 *
                        (0.5 +
                            0.5 *
                                math.sin(
                                  (_pulse.value * 2 * math.pi) + i * 0.9,
                                )),
                decoration: BoxDecoration(
                  color: i.isEven ? _kGold : _kGreen,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              if (i < 4) const SizedBox(width: 5),
            ],
          ],
        );
      },
    );
  }

  Widget _errorBox(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kRed),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: _kRed, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 13.5, color: _kInk),
            ),
          ),
        ],
      ),
    );
  }

  /// Text fallback: bolna na ho to likh kar bhej do. Confirmation mein
  /// yehi field transcript edit karne ke kaam aati hai.
  Widget _textFallback() {
    final busy =
        _c.state == AssistantState.recording ||
        _c.state == AssistantState.transcribing;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            enabled: !busy,
            minLines: 1,
            maxLines: 3,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _submitText(),
            decoration: InputDecoration(
              hintText: 'Type instead… • Ya likh dein…',
              hintStyle: const TextStyle(color: _kMuted, fontSize: 14),
              filled: true,
              fillColor: _kBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: _kBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: _kBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: _kGold, width: 1.6),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: busy ? _kBorder : _kGreen,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: busy ? null : _submitText,
            child: const SizedBox(
              width: 46,
              height: 46,
              child: Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ),
      ],
    );
  }
}
