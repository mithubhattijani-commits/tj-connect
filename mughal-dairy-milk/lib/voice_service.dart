/// On-device Urdu speech-to-text for Mughal Dairy Milk voice entry.
///
/// Model: `umairmukati/urdu-fastconformer` Q8_0 GGUF
/// (135,374,848 bytes), NVIDIA Parakeet FastConformer 110M
/// fine-tuned for Urdu, CC BY 4.0. Same pinned model that passed
/// Magic Box's 2026-12-09 WER test (11.7% vs Whisper tiny 51.9%).
///
/// Engine: `transcribe_cpp` 0.1.4 (MIT), wrapping transcribe.cpp
/// v0.3.1 (ggml/GGUF) — the exact version verified in Magic Box
/// (`fastconformer_service.dart`). Do not bump without re-verifying
/// the custom catalogue entry against the new engine.
///
/// - Download-once: the package's ModelManager verifies size +
///   SHA-256 before installing, resumes interrupted downloads, and
///   never re-downloads an installed model (app updates included).
///   The 135 MB model is fetched at runtime, never bundled.
/// - ABI: the engine ships arm64-v8a + x86_64 only. On armeabi-v7a
///   (and anywhere else) [VoiceService.supported] is false and the
///   native library is never touched — callers must hide/disable
///   voice entry there instead of crashing.
/// - Input: WAV bytes, ideally 16 kHz mono PCM16 (what a recorder
///   should produce). Other PCM/float WAVs are down-mixed to mono
///   and linearly resampled to 16 kHz as a safety net.
/// - Long audio is decoded in <=60 s chunks cut at the quietest
///   point near each boundary, so a long recording never needs one
///   huge decode buffer on a low-end phone.
/// - Transcriptions are serialized: two overlapping calls queue
///   instead of loading the model into memory twice.
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:transcribe_cpp/transcribe_cpp.dart';

/// Progress callback, 0.0..1.0.
typedef VoiceProgress = void Function(double progress);

class VoiceService {
  VoiceService._();

  /// Pinned model identity. Size + SHA-256 measured from the exact
  /// hosted file that passed the Magic Box WER test; a download
  /// that does not match both is rejected by ModelManager.
  static const String modelFileName = 'urdu-fastconformer-Q8_0.gguf';
  static const int modelBytes = 135374848;
  static const String modelSha256 =
      '564e06e051ae8336a61594fbbdc8b8a01c8bef6d35dafc814e489e591c43b625';
  static const String modelUrl =
      'https://huggingface.co/umairmukati/urdu-fastconformer/resolve/main/$modelFileName';

  /// CC BY 4.0 attribution — show somewhere in the app (e.g. an
  /// About/voice-settings line) to satisfy the model licence.
  static const String attribution =
      'Urdu voice model: umairmukati/urdu-fastconformer, based on '
      'NVIDIA Parakeet (CC BY 4.0).';

  static final ModelDescriptor descriptor = ModelDescriptor(
    id: const ModelId('urdu-fastconformer-Q8_0'),
    variant: 'urdu-fastconformer',
    quant: 'Q8_0',
    // GGUF general.architecture / transcribe.cpp catalogue family.
    family: 'parakeet',
    displayName: 'Urdu FastConformer',
    languages: const ['ur'],
    license: 'CC-BY-4.0',
    parameters: 114000000,
    sizeBytes: modelBytes,
    sha256: modelSha256,
    url: Uri.parse(modelUrl),
  );

  /// True only where the bundled engine can actually run:
  /// Android arm64-v8a/x86_64 or iPhone arm64. armeabi-v7a phones
  /// get no voice entry (no crash, no missing-library error).
  static bool get supported =>
      (Platform.isAndroid &&
          (Abi.current() == Abi.androidArm64 ||
              Abi.current() == Abi.androidX64)) ||
      (Platform.isIOS && Abi.current() == Abi.iosArm64);

  static ModelManager? _manager;
  static Future<InstalledModel>? _ensureInFlight;
  static final Set<VoiceProgress> _downloadListeners = {};
  static double _lastDownloadProgress = 0;

  /// Tail of the transcription queue (see library doc).
  static Future<void> _transcribeQueue = Future.value();

  static Future<ModelManager> _openManager() async =>
      _manager ??= await ModelManager.open(catalog: ModelCatalog([descriptor]));

  /// True when the model is downloaded and verified on disk.
  /// Pure status check, no network, never throws.
  static Future<bool> isReady() async {
    if (!supported) return false;
    try {
      final manager = await _openManager();
      return manager.installed.value[descriptor.id] == ModelStatus.installed;
    } catch (_) {
      return false;
    }
  }

  /// Downloads the model once (resuming a partial download),
  /// verifying size + SHA-256 before it counts as installed.
  /// Concurrent callers share one transfer and every caller's
  /// [onProgress] (0..1) is fed, including late joiners, who first
  /// receive the latest known fraction. Throws
  /// [UnsupportedError] on unsupported ABIs and rethrows download
  /// failures so the UI can offer a retry.
  static Future<InstalledModel> ensureModel({VoiceProgress? onProgress}) {
    if (!supported) {
      return Future.error(
        UnsupportedError('Urdu voice model needs arm64/x86_64 Android'),
      );
    }
    if (onProgress != null) {
      _downloadListeners.add(onProgress);
      // A caller joining mid-download should not sit at 0%.
      if (_ensureInFlight != null && _lastDownloadProgress > 0) {
        onProgress(_lastDownloadProgress);
      }
    }
    final inFlight = _ensureInFlight;
    if (inFlight != null) {
      return inFlight.whenComplete(() {
        if (onProgress != null) _downloadListeners.remove(onProgress);
      });
    }
    _lastDownloadProgress = 0;
    final future = _ensureModel();
    _ensureInFlight = future;
    // Clear the shared slot when done so a later retry can run;
    // the error itself still propagates to every waiter.
    unawaited(
      future.then<void>(
        (_) {
          if (identical(_ensureInFlight, future)) _ensureInFlight = null;
        },
        onError: (_) {
          if (identical(_ensureInFlight, future)) _ensureInFlight = null;
        },
      ),
    );
    return future.whenComplete(() {
      if (onProgress != null) _downloadListeners.remove(onProgress);
    });
  }

  static void _reportDownload(double fraction) {
    _lastDownloadProgress = fraction.clamp(0.0, 1.0);
    for (final listener in List.of(_downloadListeners)) {
      listener(_lastDownloadProgress);
    }
  }

  static Future<InstalledModel> _ensureModel() async {
    final manager = await _openManager();
    StreamSubscription<DownloadProgress>? sub;
    // progressOf exists once the transfer starts; poll briefly for
    // it so early progress is not missed. Best-effort only.
    unawaited(() async {
      for (var i = 0; i < 50 && sub == null; i++) {
        final live = manager.progressOf(descriptor.id);
        if (live != null) {
          sub = live.stream.listen((p) => _reportDownload(p.fraction));
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }());
    try {
      final model = await manager.ensure(descriptor.id);
      _reportDownload(1.0);
      return model;
    } finally {
      await sub?.cancel();
    }
  }

  /// Transcribes WAV [wavBytes] (16 kHz mono preferred) to Urdu
  /// text. Downloads the model first if needed
  /// ([onDownloadProgress] 0..1); [onProgress] reports decode
  /// progress per chunk (0..1, ends at 1.0).
  ///
  /// Returns the trimmed transcript, which may be empty when no
  /// speech was recognised. Throws [UnsupportedError] on
  /// unsupported ABIs, [FormatException] for non-WAV / unsupported
  /// WAV input, and rethrows model/download/engine failures.
  static Future<String> transcribeWav(
    Uint8List wavBytes, {
    VoiceProgress? onDownloadProgress,
    VoiceProgress? onProgress,
  }) {
    if (!supported) {
      return Future.error(
        UnsupportedError('Urdu voice model needs arm64/x86_64 Android'),
      );
    }
    // Parse up front so bad input fails before any model download.
    final Float32List pcm;
    try {
      pcm = wavToFloatPcm(wavBytes);
    } on FormatException {
      rethrow;
    }
    if (pcm.isEmpty) {
      return Future.error(
        const FormatException('Voice recording has no audio samples'),
      );
    }
    // Serialize: queue behind any transcription already running.
    final result = _transcribeQueue.then(
      (_) => _transcribePcm(
        pcm,
        onDownloadProgress: onDownloadProgress,
        onProgress: onProgress,
      ),
    );
    _transcribeQueue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Same as [transcribeWav], reading the WAV from [path] first
  /// (e.g. the file a recorder just wrote).
  static Future<String> transcribeFile(
    String path, {
    VoiceProgress? onDownloadProgress,
    VoiceProgress? onProgress,
  }) async {
    final bytes = await File(path).readAsBytes();
    return transcribeWav(
      bytes,
      onDownloadProgress: onDownloadProgress,
      onProgress: onProgress,
    );
  }

  static Future<String> _transcribePcm(
    Float32List pcm, {
    VoiceProgress? onDownloadProgress,
    VoiceProgress? onProgress,
  }) async {
    final model = await ensureModel(onProgress: onDownloadProgress);
    final session = await TranscribeSession.open(model);
    try {
      final parts = <String>[];
      final chunks = chunkRanges(pcm);
      for (var i = 0; i < chunks.length; i++) {
        final (start, end) = chunks[i];
        final clip = Float32List.sublistView(pcm, start, end);
        final transcript = await session.transcribe(
          clip,
          format: AudioFormat.engine,
        );
        var text = transcript.text.trim();
        // Engine-variant safety net: never lose recognised speech
        // just because the top-level text field came back empty.
        if (text.isEmpty && transcript.words.isNotEmpty) {
          text = transcript.words
              .map((w) => w.text.trim())
              .where((w) => w.isNotEmpty)
              .join(' ');
        }
        if (text.isEmpty && transcript.segments.isNotEmpty) {
          text = transcript.segments
              .map((s) => s.text.trim())
              .where((s) => s.isNotEmpty)
              .join(' ');
        }
        if (text.isNotEmpty) parts.add(text);
        onProgress?.call((i + 1) / chunks.length);
      }
      return parts.join(' ').trim();
    } finally {
      await session.dispose();
    }
  }

  /// WAV bytes -> 16 kHz mono float32 PCM in [-1, 1].
  ///
  /// Accepts PCM (8/16/24/32-bit) and IEEE-float (32/64-bit) WAV,
  /// any channel count (down-mixed) and sample rate (linearly
  /// resampled to 16 kHz); 16 kHz mono PCM16 passes through
  /// untouched. Throws [FormatException] for anything else.
  /// Exposed for unit tests.
  static Float32List wavToFloatPcm(Uint8List wavBytes) {
    final wav = _parseWav(wavBytes);
    if (wav == null) {
      throw const FormatException('Not a supported WAV file');
    }
    final mono = _decodeMono(wav);
    if (wav.sampleRate == 16000) return mono;
    return _resample(mono, wav.sampleRate, 16000);
  }

  /// Decode chunk ranges (sample offsets) of at most [maxSeconds]
  /// each. Boundaries after the first chunk are moved to the
  /// quietest 200 ms window within ±5 s of the nominal cut, so a
  /// word is not sliced in half when a pause is nearby.
  /// Exposed for unit tests.
  static List<(int, int)> chunkRanges(Float32List pcm, {int maxSeconds = 60}) {
    const rate = 16000;
    final maxSamples = maxSeconds * rate;
    if (pcm.length <= maxSamples) return [(0, pcm.length)];
    final ranges = <(int, int)>[];
    var start = 0;
    while (pcm.length - start > maxSamples) {
      final nominal = start + maxSamples;
      final cut = _quietestCut(pcm, nominal, 5 * rate);
      ranges.add((start, cut));
      start = cut;
    }
    ranges.add((start, pcm.length));
    return ranges;
  }

  static int _quietestCut(Float32List pcm, int nominal, int radius) {
    const window = 3200; // 200 ms at 16 kHz
    final lo = math.max(window, nominal - radius);
    final hi = math.min(pcm.length - window, nominal + radius);
    if (hi <= lo) return nominal;
    var best = nominal;
    var bestEnergy = double.infinity;
    // Step 50 ms: fine enough to find a pause, cheap on 10 s span.
    for (var c = lo; c <= hi; c += 800) {
      var energy = 0.0;
      for (var i = c - window ~/ 2; i < c + window ~/ 2; i++) {
        energy += pcm[i] * pcm[i];
      }
      if (energy < bestEnergy) {
        bestEnergy = energy;
        best = c;
      }
    }
    return best;
  }
}

// ---------------------------------------------------------------------------
// Minimal WAV reader (inline so this service stays a single file).
// RIFF chunks may appear in any order; odd-sized chunks are skipped
// with their pad byte, like a real RIFF reader. WAVE_FORMAT_EXTENSIBLE
// (0xFFFE) is unwrapped to its PCM/float sub-format.
// ---------------------------------------------------------------------------

class _Wav {
  final int format; // 1 = PCM integer, 3 = IEEE float
  final int sampleRate;
  final int channels;
  final int bitsPerSample;
  final Uint8List pcm; // data chunk bytes, without header

  const _Wav({
    required this.format,
    required this.sampleRate,
    required this.channels,
    required this.bitsPerSample,
    required this.pcm,
  });

  int get bytesPerSample => bitsPerSample ~/ 8;
  int get blockAlign => channels * bytesPerSample;
  int get frameCount => blockAlign > 0 ? pcm.length ~/ blockAlign : 0;
}

_Wav? _parseWav(Uint8List bytes) {
  if (bytes.length < 44) return null;
  final d = ByteData.sublistView(bytes);
  if (d.getUint32(0, Endian.little) != 0x46464952) return null; // 'RIFF'
  if (d.getUint32(8, Endian.little) != 0x45564157) return null; // 'WAVE'

  int? format;
  int? channels;
  int? sampleRate;
  int? bitsPerSample;
  int? dataOffset;
  int? dataSize;

  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final id = d.getUint32(offset, Endian.little);
    final size = d.getUint32(offset + 4, Endian.little);
    final body = offset + 8;
    if (body + size > bytes.length) {
      // Truncated final chunk: keep a partial 'data' chunk rather
      // than losing a recording whose header overstates its size
      // (some recorders patch sizes only on clean stop).
      if (id == 0x61746164 && dataOffset == null) {
        dataOffset = body;
        dataSize = bytes.length - body;
      }
      break;
    }
    if (id == 0x20746d66) {
      // 'fmt '
      if (size < 16) return null;
      format = d.getUint16(body, Endian.little);
      channels = d.getUint16(body + 2, Endian.little);
      sampleRate = d.getUint32(body + 4, Endian.little);
      bitsPerSample = d.getUint16(body + 14, Endian.little);
      // WAVE_FORMAT_EXTENSIBLE: real format is the first two bytes
      // of the SubFormat GUID at fmt+24.
      if (format == 0xFFFE && size >= 40) {
        format = d.getUint16(body + 24, Endian.little);
      }
    } else if (id == 0x61746164) {
      // 'data'
      dataOffset = body;
      dataSize = size;
    }
    // Chunks are word-aligned: odd sizes carry one pad byte.
    offset = body + size + (size % 2);
  }

  final supportedBits = format == 1
      ? const {8, 16, 24, 32}.contains(bitsPerSample)
      : format == 3 && const {32, 64}.contains(bitsPerSample);
  if (!supportedBits ||
      channels == null ||
      channels <= 0 ||
      sampleRate == null ||
      sampleRate <= 0 ||
      bitsPerSample == null ||
      dataOffset == null ||
      dataSize == null) {
    return null;
  }
  return _Wav(
    format: format!,
    sampleRate: sampleRate,
    channels: channels,
    bitsPerSample: bitsPerSample,
    pcm: Uint8List.sublistView(bytes, dataOffset, dataOffset + dataSize),
  );
}

/// Decodes [_Wav] to mono float samples in [-1, 1], averaging
/// channels. A single channel is returned as-is.
Float32List _decodeMono(_Wav wav) {
  final frames = wav.frameCount;
  final out = Float32List(frames);
  final data = ByteData.sublistView(wav.pcm);
  final bps = wav.bytesPerSample;
  for (var frame = 0; frame < frames; frame++) {
    var sum = 0.0;
    for (var ch = 0; ch < wav.channels; ch++) {
      final at = frame * wav.blockAlign + ch * bps;
      sum += switch ((wav.format, wav.bitsPerSample)) {
        (1, 8) => (wav.pcm[at] - 128) / 128.0,
        (1, 16) => data.getInt16(at, Endian.little) / 32768.0,
        (1, 24) => _int24(data, at) / 8388608.0,
        (1, 32) => data.getInt32(at, Endian.little) / 2147483648.0,
        (3, 32) => data.getFloat32(at, Endian.little),
        (3, 64) => data.getFloat64(at, Endian.little),
        _ => 0.0, // unreachable: _parseWav gates format/bits
      };
    }
    out[frame] = (sum / wav.channels).clamp(-1.0, 1.0);
  }
  return out;
}

int _int24(ByteData data, int at) {
  final v =
      data.getUint8(at) |
      (data.getUint8(at + 1) << 8) |
      (data.getUint8(at + 2) << 16);
  return v >= 0x800000 ? v - 0x1000000 : v;
}

/// Linear-interpolation resample. Only a safety net for non-16 kHz
/// input — the recorder should hand over 16 kHz directly.
Float32List _resample(Float32List input, int fromRate, int toRate) {
  if (input.isEmpty) return input;
  final outLength = (input.length * toRate / fromRate).round();
  final out = Float32List(math.max(outLength, 1));
  final step = fromRate / toRate;
  for (var i = 0; i < out.length; i++) {
    final pos = i * step;
    final i0 = pos.floor().clamp(0, input.length - 1);
    final i1 = math.min(i0 + 1, input.length - 1);
    final frac = pos - i0;
    out[i] = input[i0] + (input[i1] - input[i0]) * frac;
  }
  return out;
}
