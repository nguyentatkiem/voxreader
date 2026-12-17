import 'dart:io';
import 'dart:typed_data';

/// Pure-Dart 16-bit mono PCM WAV encoder for Float32 audio buffers
/// produced by on-device TTS models (Sherpa-ONNX / Piper / Kokoro).
class WavEncoder {
  static Uint8List encodePcm16({
    required Float32List samples,
    required int sampleRate,
  }) {
    const numChannels = 1;
    const bitsPerSample = 16;
    const byteRateMultiplier = numChannels * (bitsPerSample ~/ 8);
    final dataLength = samples.length * 2;
    final totalLength = 44 + dataLength;

    final buffer = ByteData(totalLength);

    // RIFF header
    _writeAscii(buffer, 0, 'RIFF');
    buffer.setUint32(4, 36 + dataLength, Endian.little);
    _writeAscii(buffer, 8, 'WAVE');

    // fmt subchunk
    _writeAscii(buffer, 12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // PCM subchunk size
    buffer.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
    buffer.setUint16(22, numChannels, Endian.little);
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * byteRateMultiplier, Endian.little);
    buffer.setUint16(32, byteRateMultiplier, Endian.little);
    buffer.setUint16(34, bitsPerSample, Endian.little);

    // data subchunk
    _writeAscii(buffer, 36, 'data');
    buffer.setUint32(40, dataLength, Endian.little);

    var offset = 44;
    for (var i = 0; i < samples.length; i++) {
      final clamped = samples[i].clamp(-1.0, 1.0);
      final pcmSample = (clamped * 32767.0).round();
      buffer.setInt16(offset, pcmSample, Endian.little);
      offset += 2;
    }

    return buffer.buffer.asUint8List();
  }

  static Future<File> writeWavFile({
    required String path,
    required Float32List samples,
    required int sampleRate,
  }) async {
    final bytes = encodePcm16(samples: samples, sampleRate: sampleRate);
    final file = File(path);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static void _writeAscii(ByteData data, int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      data.setUint8(offset + i, value.codeUnitAt(i));
    }
  }
}
