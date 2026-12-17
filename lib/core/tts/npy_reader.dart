import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Minimal NumPy `.npy` and `.npz` reader for extracting float32 tensors
/// (such as `null_spk` and `null_style` from VieNeu-TTS v3 Nano `constants.npz`).
class NpyReader {
  /// Extracts all `.npy` float32 arrays inside a `.npz` archive (ZIP).
  static Map<String, Float32List> readNpzFloat32(Uint8List npzBytes) {
    final archive = ZipDecoder().decodeBytes(npzBytes);
    final result = <String, Float32List>{};

    for (final file in archive) {
      if (!file.isFile || !file.name.endsWith('.npy')) continue;
      final key = file.name.substring(0, file.name.length - 4);
      final bytes = Uint8List.fromList(file.content as List<int>);
      final floats = readNpyFloat32(bytes);
      if (floats != null) {
        result[key] = floats;
      }
    }
    return result;
  }

  /// Parses a single NumPy v1.0/v2.0 `.npy` buffer into a `Float32List`.
  static Float32List? readNpyFloat32(Uint8List bytes) {
    if (bytes.length < 10) return null;
    // Magic: \x93NUMPY
    if (bytes[0] != 0x93 ||
        bytes[1] != 0x4E ||
        bytes[2] != 0x55 ||
        bytes[3] != 0x4D ||
        bytes[4] != 0x50 ||
        bytes[5] != 0x59) {
      return null;
    }

    final major = bytes[6];
    final view = ByteData.sublistView(bytes);
    final int headerLen;
    final int dataOffset;
    if (major == 1) {
      headerLen = view.getUint16(8, Endian.little);
      dataOffset = 10 + headerLen;
    } else {
      headerLen = view.getUint32(8, Endian.little);
      dataOffset = 12 + headerLen;
    }

    if (dataOffset > bytes.length) return null;
    final headerStr = ascii.decode(bytes.sublist(dataOffset - headerLen, dataOffset));
    final payload = bytes.sublist(dataOffset);
    final payloadView = ByteData.sublistView(payload);

    if (headerStr.contains("'<f4'") || headerStr.contains('"<f4"')) {
      final count = payload.length ~/ 4;
      final out = Float32List(count);
      for (var i = 0; i < count; i++) {
        out[i] = payloadView.getFloat32(i * 4, Endian.little);
      }
      return out;
    } else if (headerStr.contains("'<f8'") || headerStr.contains('"<f8"')) {
      final count = payload.length ~/ 8;
      final out = Float32List(count);
      for (var i = 0; i < count; i++) {
        out[i] = payloadView.getFloat64(i * 8, Endian.little);
      }
      return out;
    }
    return null;
  }
}
