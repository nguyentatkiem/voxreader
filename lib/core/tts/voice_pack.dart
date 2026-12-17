enum VoiceEngineType {
  nativeOs,
  sherpaPiper,
  sherpaKokoro,
  vieNeuServer,
  vieNeuNanoOffline,
}

class VoicePack {
  final String id;
  final String name;
  final String language; // 'vi' or 'en'
  final String localeCode; // 'vi-VN' or 'en-US'
  final String description;
  final int sizeMb;
  final VoiceEngineType engineType;
  final String? downloadUrl;
  final String? modelFileName;
  final int defaultSpeakerId;
  final String? remoteVoiceName;

  const VoicePack({
    required this.id,
    required this.name,
    required this.language,
    required this.localeCode,
    required this.description,
    required this.sizeMb,
    required this.engineType,
    this.downloadUrl,
    this.modelFileName,
    this.defaultSpeakerId = 0,
    this.remoteVoiceName,
  });

  bool get isBuiltIn => engineType == VoiceEngineType.nativeOs;
  bool get isVieNeu => engineType == VoiceEngineType.vieNeuServer;
  bool get isVieNeuNano => engineType == VoiceEngineType.vieNeuNanoOffline;
  bool get isNeuralOffline =>
      engineType == VoiceEngineType.sherpaPiper ||
      engineType == VoiceEngineType.sherpaKokoro;

  factory VoicePack.vieNeuNano({
    required String voiceName,
    String description = '',
    String gender = '',
  }) {
    final descParts = <String>[
      if (gender.isNotEmpty) gender,
      if (description.isNotEmpty) description,
    ];
    return VoicePack(
      id: 'vieneu_nano_$voiceName',
      name: 'VieNeu Nano — $voiceName',
      language: 'vi',
      localeCode: 'vi-VN',
      description: descParts.isNotEmpty
          ? descParts.join(' • ')
          : 'Giọng AI VieNeu v3 Nano chạy 100% offline ngay trên điện thoại.',
      sizeMb: 269,
      engineType: VoiceEngineType.vieNeuNanoOffline,
      remoteVoiceName: voiceName,
    );
  }

  factory VoicePack.vieNeu({
    required String voiceName,
    String description = '',
    String gender = '',
  }) {
    final descParts = <String>[
      if (gender.isNotEmpty) gender,
      if (description.isNotEmpty) description,
    ];
    return VoicePack(
      id: 'vieneu_$voiceName',
      name: 'VieNeu — $voiceName',
      language: 'vi',
      localeCode: 'vi-VN',
      description: descParts.isNotEmpty
          ? descParts.join(' • ')
          : 'Giọng AI 48kHz từ VieNeu-TTS trên máy Mac của bạn.',
      sizeMb: 0,
      engineType: VoiceEngineType.vieNeuServer,
      remoteVoiceName: voiceName,
    );
  }
}

class VoiceCatalog {
  static const List<VoicePack> all = [
    VoicePack(
      id: 'native_vi',
      name: 'Giọng hệ thống (Tiếng Việt)',
      language: 'vi',
      localeCode: 'vi-VN',
      description: 'Có sẵn trên máy, 0 MB, dùng được ngay lập tức.',
      sizeMb: 0,
      engineType: VoiceEngineType.nativeOs,
    ),
    VoicePack(
      id: 'native_en',
      name: 'System Voice (English)',
      language: 'en',
      localeCode: 'en-US',
      description: 'Built-in OS voice, 0 MB, ready instantly.',
      sizeMb: 0,
      engineType: VoiceEngineType.nativeOs,
    ),
    VoicePack(
      id: 'piper_vi_vais1000',
      name: 'Piper AI — Tiếng Việt (Nữ)',
      language: 'vi',
      localeCode: 'vi-VN',
      description: 'Giọng AI VITS chạy 100% offline, phát âm tự nhiên.',
      sizeMb: 63,
      engineType: VoiceEngineType.sherpaPiper,
      downloadUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-vi_VN-vais1000-medium.tar.bz2',
      modelFileName: 'vi_VN-vais1000-medium.onnx',
    ),
    VoicePack(
      id: 'piper_vi_25hours_low',
      name: 'Piper AI — Tiếng Việt (Siêu nhẹ)',
      language: 'vi',
      localeCode: 'vi-VN',
      description: 'Bản nhẹ (~20 MB), chạy mượt và tiết kiệm pin trên máy tầm trung.',
      sizeMb: 20,
      engineType: VoiceEngineType.sherpaPiper,
      downloadUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-vi_VN-25hours_single-low.tar.bz2',
      modelFileName: 'vi_VN-25hours_single-low.onnx',
    ),
    VoicePack(
      id: 'piper_en_lessac',
      name: 'Piper AI — English US (Lessac)',
      language: 'en',
      localeCode: 'en-US',
      description: 'Natural offline English neural voice (Sherpa-ONNX).',
      sizeMb: 63,
      engineType: VoiceEngineType.sherpaPiper,
      downloadUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_US-lessac-medium.tar.bz2',
      modelFileName: 'en_US-lessac-medium.onnx',
    ),
    VoicePack(
      id: 'kokoro_en_v019',
      name: 'Kokoro-82M — English Studio AI',
      language: 'en',
      localeCode: 'en-US',
      description: 'Giọng AI cao cấp tiệm cận studio, chạy 100% offline trên máy.',
      sizeMb: 120,
      engineType: VoiceEngineType.sherpaKokoro,
      downloadUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-en-v0_19.tar.bz2',
      modelFileName: 'model.onnx',
      defaultSpeakerId: 0,
    ),
  ];

  static VoicePack byId(String id) {
    if (id.startsWith('vieneu_nano_')) {
      final voiceName = id.substring('vieneu_nano_'.length);
      return VoicePack.vieNeuNano(voiceName: voiceName);
    }
    if (id.startsWith('vieneu_')) {
      final voiceName = id.substring('vieneu_'.length);
      return VoicePack.vieNeu(voiceName: voiceName);
    }
    return all.firstWhere(
      (v) => v.id == id,
      orElse: () => all.first,
    );
  }
}
