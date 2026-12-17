class VoicePack {
  final String id;
  final String name;
  final String voiceName; // Exact VieNeu preset name, e.g. 'Mai Anh'
  final String description;
  final String gender;

  const VoicePack({
    required this.id,
    required this.name,
    required this.voiceName,
    this.description = '',
    this.gender = '',
  });

  factory VoicePack.vieNeuNano({
    required String voiceName,
    String description = '',
    String gender = '',
  }) {
    return VoicePack(
      id: 'vieneu_nano_$voiceName',
      name: 'VieNeu — $voiceName',
      voiceName: voiceName,
      description: description.isNotEmpty
          ? description
          : 'Giọng đọc AI VieNeu chạy 100% offline trên điện thoại.',
      gender: gender,
    );
  }
}

class VoiceCatalog {
  static const String defaultVoiceName = 'Mai Anh';

  static VoicePack get defaultVoice =>
      VoicePack.vieNeuNano(voiceName: defaultVoiceName);

  static VoicePack byId(String id) {
    if (id.startsWith('vieneu_nano_')) {
      final voiceName = id.substring('vieneu_nano_'.length);
      if (voiceName.isNotEmpty) {
        return VoicePack.vieNeuNano(voiceName: voiceName);
      }
    }
    return defaultVoice;
  }
}
