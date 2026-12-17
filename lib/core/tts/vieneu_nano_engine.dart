import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'npy_reader.dart';
import 'vieneu_g2p.dart';
import 'voice_pack.dart';
import 'wav_encoder.dart';

class VieNeuNanoVoicePreset {
  final String name;
  final String description;
  final String gender;
  final Float32List speakerEmb; // [192]
  final Float32List styleTokens; // [50 * 256]

  const VieNeuNanoVoicePreset({
    required this.name,
    required this.description,
    required this.gender,
    required this.speakerEmb,
    required this.styleTokens,
  });
}

/// 100% On-Device Offline VieNeu-TTS v3 Nano engine (24 kHz, 11 Vietnamese voices).
/// Works on BOTH iOS and Android via `flutter_onnxruntime` with zero server cost.
class VieNeuNanoOfflineEngine {
  static const int sampleRate = 24000;
  static const String _primaryBaseUrl =
      'https://pub-ea09e7340d754e50a7d9d7d5bc18107e.r2.dev/vieneu-v3-nano';
  static const String _fallbackBaseUrl =
      'https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Nano/resolve/main';

  static const List<String> requiredFiles = [
    'config.json',
    'constants.npz',
    'duration_predictor.onnx',
    'text_encoder.onnx',
    'codec_decoder.onnx',
    'vector_estimator.onnx',
  ];

  final VieNeuG2p _g2p = VieNeuG2p();
  final OnnxRuntime _ort = OnnxRuntime();
  final math.Random _rng = math.Random();

  Map<String, VieNeuNanoVoicePreset>? _presets;
  OrtSession? _sText;
  OrtSession? _sDur;
  OrtSession? _sVe;
  OrtSession? _sDec;

  Map<String, int> _vocab = const {};
  Map<String, String> _emotionMap = const {};
  int _bosId = 1;
  int _eosId = 2;
  int _padId = 0;
  double _fps = 24000.0 / 256.0 / 6.0;

  OrtValue? _nullSpkVal;
  OrtValue? _nullStyleVal;
  OrtValue? _nullCtxVal;
  OrtValue? _nullMaskVal;

  bool get isLoaded => _sText != null && _sDur != null && _sVe != null && _sDec != null;

  Future<Directory> modelDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'voices', 'vieneu_v3_nano'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<bool> isModelInstalled() async {
    final dir = await modelDir();
    for (final fn in requiredFiles) {
      final f = File(p.join(dir.path, fn));
      if (!await f.exists() || await f.length() == 0) {
        return false;
      }
    }
    return true;
  }

  Future<void> deleteModel() async {
    await dispose();
    final dir = await modelDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// Downloads all 6 VieNeu-TTS v3 Nano files from HuggingFace with live progress.
  Future<void> downloadModel({
    required void Function(double progress, String status) onProgress,
  }) async {
    final dir = await modelDir();
    final client = http.Client();

    try {
      const totalExpectedBytes = 270 * 1024 * 1024;
      var downloadedTotal = 0;

      for (var i = 0; i < requiredFiles.length; i++) {
        final fn = requiredFiles[i];
        final target = File(p.join(dir.path, fn));
        if (await target.exists() && await target.length() > 0) {
          downloadedTotal += await target.length();
          continue;
        }

        onProgress(
          (downloadedTotal / totalExpectedBytes).clamp(0.01, 0.98),
          'Đang tải $fn (${i + 1}/${requiredFiles.length})...',
        );

        http.StreamedResponse res = await client.send(
          http.Request('GET', Uri.parse('$_primaryBaseUrl/$fn')),
        );
        if (res.statusCode < 200 || res.statusCode >= 300) {
          res = await client.send(
            http.Request('GET', Uri.parse('$_fallbackBaseUrl/$fn')),
          );
        }
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('Tải $fn thất bại (HTTP ${res.statusCode})');
        }

        final tempFile = File('${target.path}.part');
        final sink = tempFile.openWrite();
        await for (final chunk in res.stream) {
          sink.add(chunk);
          downloadedTotal += chunk.length;
          final mb = (downloadedTotal / (1024 * 1024)).toStringAsFixed(1);
          onProgress(
            (downloadedTotal / totalExpectedBytes).clamp(0.01, 0.99),
            'Đang tải $fn ($mb / ~269 MB)...',
          );
        }
        await sink.flush();
        await sink.close();
        await tempFile.rename(target.path);
      }

      onProgress(1.0, 'Đã cài xong VieNeu-TTS v3 Nano!');
    } finally {
      client.close();
    }
  }

  /// Loads the 11 bundled preset voices from `assets/voices_v3_nano.json`.
  Future<List<VoicePack>> loadPresetVoicePacks() async {
    await _ensurePresetsLoaded();
    return _presets!.values
        .map(
          (preset) => VoicePack.vieNeuNano(
            voiceName: preset.name,
            description: preset.description,
            gender: preset.gender,
          ),
        )
        .toList();
  }

  Future<void> _ensurePresetsLoaded() async {
    if (_presets != null) return;
    final raw = await rootBundle.loadString('assets/voices_v3_nano.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final presetsJson = decoded['presets'] as Map<String, dynamic>? ?? {};

    final map = <String, VieNeuNanoVoicePreset>{};
    for (final entry in presetsJson.entries) {
      final v = entry.value as Map<String, dynamic>;
      final spkList = (v['speaker_emb'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList();
      final styleNested = v['style'] as List<dynamic>;
      final flatStyle = <double>[];
      for (final row in styleNested) {
        for (final val in (row as List<dynamic>)) {
          flatStyle.add((val as num).toDouble());
        }
      }

      map[entry.key] = VieNeuNanoVoicePreset(
        name: entry.key,
        description: (v['description'] ?? '').toString(),
        gender: (v['gender'] ?? '').toString(),
        speakerEmb: Float32List.fromList(spkList),
        styleTokens: Float32List.fromList(flatStyle),
      );
    }
    _presets = map;
  }

  Future<void> _ensureSessionsLoaded() async {
    if (isLoaded) return;
    if (!await isModelInstalled()) {
      throw StateError(
        'Chưa tải gói model VieNeu v3 Nano (~269 MB). Hãy vào tab Giọng đọc để tải về máy.',
      );
    }

    await _g2p.ensureLoaded();
    await _ensurePresetsLoaded();

    final dir = await modelDir();
    final cfgJson = jsonDecode(
      await File(p.join(dir.path, 'config.json')).readAsString(),
    ) as Map<String, dynamic>;

    final rawVocab = cfgJson['vocab'] as Map<String, dynamic>? ?? {};
    _vocab = rawVocab.map((k, v) => MapEntry(k, (v as num).toInt()));
    final rawEmo = cfgJson['emotion_tags'] as Map<String, dynamic>? ?? {};
    _emotionMap = rawEmo.map((k, v) => MapEntry(k, v.toString()));
    _bosId = (cfgJson['bos_id'] as num?)?.toInt() ?? 1;
    _eosId = (cfgJson['eos_id'] as num?)?.toInt() ?? 2;
    _padId = (cfgJson['pad_id'] as num?)?.toInt() ?? 0;
    _fps = (cfgJson['flow_fps'] as num?)?.toDouble() ?? (24000.0 / 256.0 / 6.0);

    final npzBytes = await File(p.join(dir.path, 'constants.npz')).readAsBytes();
    final constants = NpyReader.readNpzFloat32(npzBytes);
    final nullSpk = constants['null_spk'];
    final nullStyle = constants['null_style'];
    if (nullSpk == null || nullStyle == null) {
      throw const FormatException('constants.npz thiếu null_spk hoặc null_style');
    }

    final opts = OrtSessionOptions(intraOpNumThreads: 4);
    _sText = await _ort.createSession(p.join(dir.path, 'text_encoder.onnx'), options: opts);
    _sDur = await _ort.createSession(p.join(dir.path, 'duration_predictor.onnx'), options: opts);
    _sVe = await _ort.createSession(p.join(dir.path, 'vector_estimator.onnx'), options: opts);
    _sDec = await _ort.createSession(p.join(dir.path, 'codec_decoder.onnx'), options: opts);

    _nullSpkVal = await OrtValue.fromList(nullSpk, [1, 192]);
    _nullStyleVal = await OrtValue.fromList(nullStyle, [1, 50, 256]);
    _nullMaskVal = await OrtValue.fromList([true, true], [1, 2]);

    final nullIdsVal = await OrtValue.fromList(
      Int64List.fromList([_bosId, _eosId]),
      [1, 2],
    );
    try {
      final nullOut = await _sText!.run({
        'ids': nullIdsVal,
        'style': _nullStyleVal!,
      });
      _nullCtxVal = nullOut.values.first;
    } finally {
      await nullIdsVal.dispose();
    }
  }

  Int64List _encodePhones(String phonemes) {
    var s = phonemes;
    for (final entry in _emotionMap.entries) {
      s = s.replaceAll(entry.key, entry.value);
    }
    final ids = <int>[_bosId];
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      final id = _vocab[ch];
      if (id != null) {
        ids.add(id);
      }
    }
    ids.add(_eosId);
    return Int64List.fromList(ids);
  }

  Float32List _gaussianNoise(int count) {
    final out = Float32List(count);
    var i = 0;
    while (i < count) {
      final u1 = math.max(_rng.nextDouble(), 1e-7);
      final u2 = _rng.nextDouble();
      final r = math.sqrt(-2.0 * math.log(u1));
      final theta = 2.0 * math.pi * u2;
      out[i] = r * math.cos(theta);
      if (i + 1 < count) {
        out[i + 1] = r * math.sin(theta);
      }
      i += 2;
    }
    return out;
  }

  /// Synthesizes [text] completely offline on-device into a cached 24 kHz `.wav` file.
  Future<String> synthesizeToWav({
    required String text,
    required String voiceName,
    required String cacheKey,
    int steps = 10,
    double cfg = 2.5,
    double sway = -1.0,
    double speed = 1.0,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'tts_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final safeKey = cacheKey.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final wavPath = p.join(cacheDir.path, '$safeKey.wav');
    final existingFile = File(wavPath);
    if (await existingFile.exists() && await existingFile.length() > 44) {
      return wavPath;
    }

    await _ensureSessionsLoaded();
    final preset = _presets![voiceName] ?? _presets!.values.first;
    final phonemes = _g2p.phonemize(text);

    final ids = _encodePhones(phonemes);
    final seqLen = ids.length;
    final mask = List<bool>.generate(seqLen, (i) => ids[i] != _padId);

    final idsVal = await OrtValue.fromList(ids, [1, seqLen]);
    final maskVal = await OrtValue.fromList(mask, [1, seqLen]);
    final spkVal = await OrtValue.fromList(preset.speakerEmb, [1, 192]);
    final styleVal = await OrtValue.fromList(preset.styleTokens, [1, 50, 256]);
    OrtValue? ctxVal;

    try {
      // 1. Text encoder
      final textOut = await _sText!.run({'ids': idsVal, 'style': styleVal});
      ctxVal = textOut.values.first;

      // 2. Duration predictor
      final durOut = await _sDur!.run({
        'ctx': ctxVal,
        'ctx_mask': maskVal,
        'spk': spkVal,
      });
      final durVal = durOut.values.first;
      final durFlat = await durVal.asFlattenedList();
      await durVal.dispose();

      final logS = (durFlat.first as num).toDouble();
      final secs = math.min(math.exp(logS) / math.max(speed, 1e-3), 15.0);
      final frames = math.max(2, (secs * _fps).round());

      // 3. Euler flow-matching loop
      final totalX = 144 * frames;
      final x = _gaussianNoise(totalX);
      final xShape = [1, 144, frames];

      final n = math.max(1, steps);
      final tg = List<double>.generate(n + 1, (i) {
        final u = i / n;
        return u + sway * (math.cos(math.pi / 2.0 * u) - 1.0 + u);
      });

      for (var i = 0; i < n; i++) {
        final xVal = await OrtValue.fromList(x, xShape);
        final tVal = await OrtValue.fromList(Float32List.fromList([tg[i]]), [1]);

        try {
          final veOut = await _sVe!.run({
            'x': xVal,
            't': tVal,
            'ctx': ctxVal,
            'ctx_mask': maskVal,
            'spk': spkVal,
            'style': styleVal,
          });
          final vVal = veOut.values.first;
          final vFlat = await vVal.asFlattenedList();
          await vVal.dispose();

          final dt = tg[i + 1] - tg[i];

          if (cfg > 0) {
            final uncondOut = await _sVe!.run({
              'x': xVal,
              't': tVal,
              'ctx': _nullCtxVal!,
              'ctx_mask': _nullMaskVal!,
              'spk': _nullSpkVal!,
              'style': _nullStyleVal!,
            });
            final vuVal = uncondOut.values.first;
            final vuFlat = await vuVal.asFlattenedList();
            await vuVal.dispose();

            for (var k = 0; k < totalX; k++) {
              final vu = (vuFlat[k] as num).toDouble();
              final v = (vFlat[k] as num).toDouble();
              x[k] = x[k] + dt * (vu + cfg * (v - vu));
            }
          } else {
            for (var k = 0; k < totalX; k++) {
              x[k] = x[k] + dt * (vFlat[k] as num).toDouble();
            }
          }
        } finally {
          await xVal.dispose();
          await tVal.dispose();
        }
      }

      // 4. Codec decoder -> 24 kHz PCM16 WAV
      final finalXVal = await OrtValue.fromList(x, xShape);
      try {
        final decOut = await _sDec!.run({'x': finalXVal});
        final wavVal = decOut.values.first;
        final wavFlat = await wavVal.asFlattenedList();
        await wavVal.dispose();

        final sampleCount = wavFlat.length;
        final samples = Float32List(sampleCount);
        final fadeSamples = math.min(240, sampleCount ~/ 4);
        for (var i = 0; i < sampleCount; i++) {
          var s = (wavFlat[i] as num).toDouble().clamp(-1.0, 1.0);
          if (i < fadeSamples && fadeSamples > 0) {
            s *= i / fadeSamples;
          } else if (i >= sampleCount - fadeSamples && fadeSamples > 0) {
            s *= (sampleCount - 1 - i) / fadeSamples;
          }
          samples[i] = s;
        }

        await WavEncoder.writeWavFile(
          path: wavPath,
          samples: samples,
          sampleRate: sampleRate,
        );
      } finally {
        await finalXVal.dispose();
      }

      return wavPath;
    } finally {
      await idsVal.dispose();
      await maskVal.dispose();
      await spkVal.dispose();
      await styleVal.dispose();
      await ctxVal?.dispose();
    }
  }

  Future<void> dispose() async {
    await _nullSpkVal?.dispose();
    await _nullStyleVal?.dispose();
    await _nullCtxVal?.dispose();
    await _nullMaskVal?.dispose();
    _nullSpkVal = null;
    _nullStyleVal = null;
    _nullCtxVal = null;
    _nullMaskVal = null;

    await _sText?.close();
    await _sDur?.close();
    await _sVe?.close();
    await _sDec?.close();
    _sText = null;
    _sDur = null;
    _sVe = null;
    _sDec = null;
  }
}
