import 'dart:io';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voice_pack.dart';

class ResolvedPiperModelPaths {
  final String modelPath;
  final String tokensPath;
  final String dataDir;

  const ResolvedPiperModelPaths({
    required this.modelPath,
    required this.tokensPath,
    required this.dataDir,
  });
}

class ResolvedKokoroModelPaths {
  final String modelPath;
  final String voicesPath;
  final String tokensPath;
  final String dataDir;

  const ResolvedKokoroModelPaths({
    required this.modelPath,
    required this.voicesPath,
    required this.tokensPath,
    required this.dataDir,
  });
}

class VoicePackManager {
  static const _activeVoiceKey = 'voxreader_active_voice_id';

  Future<Directory> _voicesRootDir() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, 'voices'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> voiceDir(String voiceId) async {
    final root = await _voicesRootDir();
    return Directory(p.join(root.path, voiceId));
  }

  Future<bool> isInstalled(VoicePack pack) async {
    if (pack.isBuiltIn) return true;
    if (pack.engineType == VoiceEngineType.sherpaKokoro) {
      return (await resolveKokoroPaths(pack)) != null;
    }
    final resolved = await resolvePiperPaths(pack);
    return resolved != null;
  }

  /// Searches the extracted folder for Kokoro-82M files (`model.onnx`, `voices.bin`, `tokens.txt`, `espeak-ng-data`).
  Future<ResolvedKokoroModelPaths?> resolveKokoroPaths(VoicePack pack) async {
    final dir = await voiceDir(pack.id);
    if (!await dir.exists()) return null;

    String? modelPath;
    String? voicesPath;
    String? tokensPath;
    String? dataDir;

    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      final name = p.basename(entity.path);
      if (entity is File) {
        if (name.endsWith('.onnx')) {
          modelPath = entity.path;
        } else if (name == 'voices.bin') {
          voicesPath = entity.path;
        } else if (name == 'tokens.txt') {
          tokensPath = entity.path;
        }
      } else if (entity is Directory && name == 'espeak-ng-data') {
        dataDir = entity.path;
      }
    }

    if (modelPath != null &&
        voicesPath != null &&
        tokensPath != null &&
        dataDir != null) {
      return ResolvedKokoroModelPaths(
        modelPath: modelPath,
        voicesPath: voicesPath,
        tokensPath: tokensPath,
        dataDir: dataDir,
      );
    }
    return null;
  }

  /// Searches the extracted folder for `.onnx`, `tokens.txt`, and `espeak-ng-data`.
  Future<ResolvedPiperModelPaths?> resolvePiperPaths(VoicePack pack) async {
    final dir = await voiceDir(pack.id);
    if (!await dir.exists()) return null;

    String? modelPath;
    String? tokensPath;
    String? dataDir;

    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      final name = p.basename(entity.path);
      if (entity is File) {
        if (name.endsWith('.onnx')) {
          modelPath = entity.path;
        } else if (name == 'tokens.txt') {
          tokensPath = entity.path;
        }
      } else if (entity is Directory && name == 'espeak-ng-data') {
        dataDir = entity.path;
      }
    }

    if (modelPath != null && tokensPath != null && dataDir != null) {
      return ResolvedPiperModelPaths(
        modelPath: modelPath,
        tokensPath: tokensPath,
        dataDir: dataDir,
      );
    }
    return null;
  }

  /// Downloads and extracts a Sherpa-ONNX Piper `.tar.bz2` voice pack with progress (0.0 -> 1.0).
  Future<void> downloadVoicePack(
    VoicePack pack, {
    required void Function(double progress, String status) onProgress,
  }) async {
    if (pack.downloadUrl == null) return;

    final targetDir = await voiceDir(pack.id);
    if (await targetDir.exists()) {
      await targetDir.delete(recursive: true);
    }
    await targetDir.create(recursive: true);

    onProgress(0.02, 'Đang kết nối máy chủ tải giọng...');

    final client = http.Client();
    final tempArchivePath = p.join(targetDir.path, '${pack.id}.tar.bz2');
    final archiveFile = File(tempArchivePath);

    try {
      final request = http.Request('GET', Uri.parse(pack.downloadUrl!));
      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Tải gói giọng thất bại (HTTP ${response.statusCode})');
      }

      final totalBytes = response.contentLength ?? (pack.sizeMb * 1024 * 1024);
      var downloadedBytes = 0;
      final sink = archiveFile.openWrite();

      await for (final chunk in response.stream) {
        sink.add(chunk);
        downloadedBytes += chunk.length;
        final downloadRatio = (downloadedBytes / totalBytes).clamp(0.0, 1.0);
        // Reserve 0.0 -> 0.80 for downloading, 0.80 -> 1.0 for extraction
        onProgress(
          downloadRatio * 0.80,
          'Đang tải ${(downloadedBytes / (1024 * 1024)).toStringAsFixed(1)} MB...',
        );
      }
      await sink.flush();
      await sink.close();

      onProgress(0.85, 'Đang giải nén model AI...');

      final compressedBytes = await archiveFile.readAsBytes();
      final tarBytes = BZip2Decoder().decodeBytes(compressedBytes);
      final archive = TarDecoder().decodeBytes(tarBytes);

      for (final file in archive) {
        final outPath = p.join(targetDir.path, file.name);
        if (file.isFile) {
          final outFile = File(outPath);
          await outFile.parent.create(recursive: true);
          await outFile.writeAsBytes(file.content as List<int>);
        } else {
          await Directory(outPath).create(recursive: true);
        }
      }

      if (await archiveFile.exists()) {
        await archiveFile.delete();
      }

      final verified = await isInstalled(pack);
      if (!verified) {
        throw Exception('Gói giọng giải nén xong nhưng thiếu file model .onnx');
      }

      onProgress(1.0, 'Đã cài đặt xong!');
    } catch (e) {
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<void> deleteVoicePack(VoicePack pack) async {
    if (pack.isBuiltIn) return;
    final dir = await voiceDir(pack.id);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    final activeId = await getActiveVoiceId();
    if (activeId == pack.id) {
      await setActiveVoiceId('native_vi');
    }
  }

  Future<String> getActiveVoiceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeVoiceKey) ?? 'native_vi';
  }

  Future<void> setActiveVoiceId(String voiceId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeVoiceKey, voiceId);
  }
}
