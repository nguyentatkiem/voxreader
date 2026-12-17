import 'dart:async';
import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

import 'voice_pack.dart';
import 'voice_pack_manager.dart';
import 'wav_encoder.dart';

/// Offline neural TTS powered by Sherpa-ONNX (Piper VITS models).
/// Synthesizes sentences to local `.wav` files so `just_audio` can play them
/// with pitch-preserving speed control (0.5x - 3.0x) and background audio support.
class SherpaPiperTtsEngine {
  static bool _bindingsInitialized = false;

  sherpa_onnx.OfflineTts? _tts;
  String? _loadedVoiceId;

  bool get isLoaded => _tts != null;
  String? get loadedVoiceId => _loadedVoiceId;

  Future<void> loadVoice({
    required VoicePack pack,
    required ResolvedPiperModelPaths paths,
  }) async {
    if (_loadedVoiceId == pack.id && _tts != null) return;

    dispose();

    if (!_bindingsInitialized) {
      sherpa_onnx.initBindings();
      _bindingsInitialized = true;
    }

    final vitsConfig = sherpa_onnx.OfflineTtsVitsModelConfig(
      model: paths.modelPath,
      tokens: paths.tokensPath,
      dataDir: paths.dataDir,
    );

    final modelConfig = sherpa_onnx.OfflineTtsModelConfig(
      vits: vitsConfig,
      numThreads: 2,
      debug: false,
      provider: 'cpu',
    );

    final config = sherpa_onnx.OfflineTtsConfig(
      model: modelConfig,
    );

    _tts = sherpa_onnx.OfflineTts(config);
    _loadedVoiceId = pack.id;
  }

  /// Loads a Kokoro-82M neural TTS model from local storage.
  Future<void> loadKokoroVoice({
    required VoicePack pack,
    required ResolvedKokoroModelPaths paths,
  }) async {
    if (_loadedVoiceId == pack.id && _tts != null) return;

    dispose();

    if (!_bindingsInitialized) {
      sherpa_onnx.initBindings();
      _bindingsInitialized = true;
    }

    final kokoroConfig = sherpa_onnx.OfflineTtsKokoroModelConfig(
      model: paths.modelPath,
      voices: paths.voicesPath,
      tokens: paths.tokensPath,
      dataDir: paths.dataDir,
    );

    final modelConfig = sherpa_onnx.OfflineTtsModelConfig(
      kokoro: kokoroConfig,
      numThreads: 2,
      debug: false,
      provider: 'cpu',
    );

    final config = sherpa_onnx.OfflineTtsConfig(
      model: modelConfig,
    );

    _tts = sherpa_onnx.OfflineTts(config);
    _loadedVoiceId = pack.id;
  }

  /// Synthesizes [text] into a cached `.wav` file and returns its file path.
  Future<String> synthesizeToWav({
    required String text,
    required String cacheKey,
    int speakerId = 0,
  }) async {
    final engine = _tts;
    if (engine == null) {
      throw StateError('SherpaPiperTtsEngine chưa được load model.');
    }

    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'tts_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final wavPath = p.join(cacheDir.path, '$cacheKey.wav');
    final existingFile = File(wavPath);
    if (await existingFile.exists()) {
      return wavPath;
    }

    final audio = engine.generate(
      text: text,
      sid: speakerId,
      speed: 1.0,
    );

    await WavEncoder.writeWavFile(
      path: wavPath,
      samples: audio.samples,
      sampleRate: audio.sampleRate,
    );

    return wavPath;
  }

  void dispose() {
    _tts?.free();
    _tts = null;
    _loadedVoiceId = null;
  }
}

/// Built-in OS TTS fallback (`AVSpeechSynthesizer` on iOS, `TextToSpeech` on Android).
/// Works immediately with 0 MB download.
class NativeTtsEngine {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  void Function()? _onComplete;

  Future<void> init({
    required String localeCode,
    required void Function() onComplete,
  }) async {
    _onComplete = onComplete;
    if (!_initialized) {
      await _tts.awaitSpeakCompletion(false);
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ],
        IosTextToSpeechAudioMode.spokenAudio,
      );
      _tts.setCompletionHandler(() {
        _onComplete?.call();
      });
      _initialized = true;
    }
    await _tts.setLanguage(localeCode);
  }

  Future<void> speak(String text, {required double speed}) async {
    // Map 0.5x..3.0x reader speed to flutter_tts normalized speechRate (0.25..1.0)
    final normalizedRate = (speed * 0.5).clamp(0.2, 1.0);
    await _tts.setSpeechRate(normalizedRate);
    await _tts.speak(text);
  }

  Future<void> stop() async {
    await _tts.stop();
  }
}
