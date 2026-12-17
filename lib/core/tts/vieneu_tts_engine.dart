import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voice_pack.dart';

/// Client for local/LAN VieNeu-TTS v3 Turbo OpenAI-compatible Speech Server
/// (`apps/openai_speech.py`: GET /v1/voices, POST /v1/audio/speech).
class VieNeuTtsEngine {
  static const String defaultServerUrl = 'http://192.168.0.177:8000';
  static const String _serverUrlPrefKey = 'voxreader_vieneu_server_url';

  final http.Client _client;

  VieNeuTtsEngine({http.Client? client}) : _client = client ?? http.Client();

  Future<String> getServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_serverUrlPrefKey)?.trim();
    if (saved != null && saved.isNotEmpty) {
      return _normalizeBaseUrl(saved);
    }
    return defaultServerUrl;
  }

  Future<void> setServerUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlPrefKey, _normalizeBaseUrl(url));
  }

  static String _normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return defaultServerUrl;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Future<bool> checkHealth([String? overrideBaseUrl]) async {
    final baseUrl = _normalizeBaseUrl(overrideBaseUrl ?? await getServerUrl());
    try {
      final res = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 4));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Fetches all preset & custom cloned voices from `GET /v1/voices`.
  Future<List<VoicePack>> fetchVoices([String? overrideBaseUrl]) async {
    final baseUrl = _normalizeBaseUrl(overrideBaseUrl ?? await getServerUrl());
    final res = await _client
        .get(Uri.parse('$baseUrl/v1/voices'))
        .timeout(const Duration(seconds: 8));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Không lấy được danh sách giọng VieNeu (HTTP ${res.statusCode})');
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final data = (decoded['data'] as List<dynamic>? ?? const []);

    return data.whereType<Map<String, dynamic>>().map((item) {
      final name = (item['name'] ?? item['id'] ?? '').toString().trim();
      final desc = (item['description'] ?? '').toString().trim();
      final gender = (item['gender'] ?? '').toString().trim();
      return VoicePack.vieNeu(
        voiceName: name,
        description: desc,
        gender: gender,
      );
    }).where((v) => (v.remoteVoiceName ?? '').isNotEmpty).toList();
  }

  /// Synthesizes [text] using VieNeu-TTS and caches the resulting `.wav` locally.
  Future<String> synthesizeToWav({
    required String text,
    required String voiceName,
    required String cacheKey,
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

    final baseUrl = await getServerUrl();
    final response = await _client
        .post(
          Uri.parse('$baseUrl/v1/audio/speech'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': 'vieneu-v3-turbo',
            'input': text,
            'voice': voiceName,
            'response_format': 'wav',
            'sample_rate': 24000,
          }),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'VieNeu Server lỗi (HTTP ${response.statusCode}): ${utf8.decode(response.bodyBytes, allowMalformed: true)}',
      );
    }

    final fixedBytes = fixStreamingWavHeader(response.bodyBytes);
    await existingFile.writeAsBytes(fixedBytes, flush: true);
    return wavPath;
  }

  /// Patches streaming WAV headers whose RIFF / data sizes are unknown (0 or 0xFFFFFFFF)
  /// so iOS AVPlayer (`just_audio`) plays the cached file cleanly.
  static Uint8List fixStreamingWavHeader(Uint8List rawBytes) {
    if (rawBytes.length <= 44) return rawBytes;
    if (rawBytes[0] != 0x52 || // R
        rawBytes[1] != 0x49 || // I
        rawBytes[2] != 0x46 || // F
        rawBytes[3] != 0x46) { // F
      return rawBytes;
    }

    final copy = Uint8List.fromList(rawBytes);
    final view = ByteData.sublistView(copy);
    view.setUint32(4, copy.length - 8, Endian.little);

    // Find the 'data' chunk dynamically (usually at offset 36)
    var offset = 12;
    while (offset + 8 <= copy.length) {
      final isData = copy[offset] == 0x64 && // d
          copy[offset + 1] == 0x61 && // a
          copy[offset + 2] == 0x74 && // t
          copy[offset + 3] == 0x61; // a
      if (isData) {
        final dataSize = copy.length - (offset + 8);
        view.setUint32(offset + 4, dataSize, Endian.little);
        break;
      }
      final chunkSize = view.getUint32(offset + 4, Endian.little);
      if (chunkSize == 0 || offset + 8 + chunkSize > copy.length) break;
      offset += 8 + chunkSize;
    }

    return copy;
  }

  void dispose() {
    _client.close();
  }
}
