import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:voxreader/core/tts/vieneu_g2p.dart';
import 'package:voxreader/core/tts/vieneu_tts_engine.dart';
import 'package:voxreader/core/tts/voice_pack.dart';

void main() {
  group('VoiceCatalog Phase 3 voices', () {
    test('includes Kokoro-82M and lightweight Vietnamese Piper voice', () {
      final kokoro = VoiceCatalog.byId('kokoro_en_v019');
      final viLight = VoiceCatalog.byId('piper_vi_25hours_low');

      expect(kokoro.engineType, VoiceEngineType.sherpaKokoro);
      expect(kokoro.isNeuralOffline, true);
      expect(kokoro.downloadUrl, isNotNull);

      expect(viLight.engineType, VoiceEngineType.sherpaPiper);
      expect(viLight.language, 'vi');
      expect(viLight.sizeMb, lessThanOrEqualTo(25));
    });

    test('reconstructs VieNeu voice by id and patches streaming WAV header', () {
      final voice = VoiceCatalog.byId('vieneu_Mai Anh');
      expect(voice.isVieNeu, true);
      expect(voice.remoteVoiceName, 'Mai Anh');

      // Build a fake streaming WAV with unknown 0xFFFFFFFF sizes
      final raw = Uint8List(64);
      raw.setRange(0, 4, 'RIFF'.codeUnits);
      raw.setRange(8, 12, 'WAVE'.codeUnits);
      raw.setRange(12, 16, 'fmt '.codeUnits);
      final bd = ByteData.sublistView(raw);
      bd.setUint32(4, 0xFFFFFFFF, Endian.little);
      bd.setUint32(16, 16, Endian.little);
      raw.setRange(36, 40, 'data'.codeUnits);
      bd.setUint32(40, 0xFFFFFFFF, Endian.little);

      final fixed = VieNeuTtsEngine.fixStreamingWavHeader(raw);
      final fixedView = ByteData.sublistView(fixed);
      expect(fixedView.getUint32(4, Endian.little), 64 - 8);
      expect(fixedView.getUint32(40, Endian.little), 64 - 44);
    });

    test('reconstructs VieNeu Nano offline voice and normalizes Vietnamese text', () {
      final nano = VoiceCatalog.byId('vieneu_nano_Trúc Ly');
      expect(nano.isVieNeuNano, true);
      expect(nano.remoteVoiceName, 'Trúc Ly');

      expect(
        VieNeuG2p.normalizeVietnameseText('Tốc độ 1.5 và 50%'),
        'Tốc độ một phẩy năm và năm mươi phần trăm',
      );

      final g2p = VieNeuG2p()
        ..loadFromMap({'xin': 'sˈin', 'chào': 'tʃˈaː2w'});
      expect(g2p.phonemize('Xin chào'), 'sˈin tʃˈaː2w.');
    });
  });
}
