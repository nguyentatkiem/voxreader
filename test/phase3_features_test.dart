import 'package:flutter_test/flutter_test.dart';
import 'package:voxreader/core/tts/vieneu_g2p.dart';
import 'package:voxreader/core/tts/voice_pack.dart';

void main() {
  group('VieNeu Offline Voice & G2P', () {
    test('defaults to Mai Anh and reconstructs VieNeu Nano voices by id', () {
      expect(VoiceCatalog.defaultVoice.voiceName, 'Mai Anh');

      final nano = VoiceCatalog.byId('vieneu_nano_Trúc Ly');
      expect(nano.voiceName, 'Trúc Ly');
      expect(nano.name, 'VieNeu — Trúc Ly');

      final fallback = VoiceCatalog.byId('unknown_id');
      expect(fallback.voiceName, 'Mai Anh');
    });

    test('normalizes Vietnamese numbers and phonemizes text', () {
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
