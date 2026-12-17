import 'package:google_mlkit_translation/google_mlkit_translation.dart';

class TranslationLanguageOption {
  final String code;
  final String label;
  final TranslateLanguage mlKitLang;

  const TranslationLanguageOption({
    required this.code,
    required this.label,
    required this.mlKitLang,
  });
}

/// On-device offline translation powered by Google ML Kit (~30 MB per language model).
class OfflineTranslationService {
  static const List<TranslationLanguageOption> supportedLanguages = [
    TranslationLanguageOption(
      code: 'vi',
      label: 'Tiếng Việt',
      mlKitLang: TranslateLanguage.vietnamese,
    ),
    TranslationLanguageOption(
      code: 'en',
      label: 'English',
      mlKitLang: TranslateLanguage.english,
    ),
    TranslationLanguageOption(
      code: 'ja',
      label: '日本語',
      mlKitLang: TranslateLanguage.japanese,
    ),
    TranslationLanguageOption(
      code: 'zh',
      label: '中文',
      mlKitLang: TranslateLanguage.chinese,
    ),
    TranslationLanguageOption(
      code: 'ko',
      label: '한국어',
      mlKitLang: TranslateLanguage.korean,
    ),
    TranslationLanguageOption(
      code: 'fr',
      label: 'Français',
      mlKitLang: TranslateLanguage.french,
    ),
  ];

  final OnDeviceTranslatorModelManager _modelManager =
      OnDeviceTranslatorModelManager();
  final Map<String, OnDeviceTranslator> _translators = {};

  static TranslateLanguage resolveLanguage(String code) {
    final normalized = code.toLowerCase().split('-').first;
    final match = supportedLanguages.where((l) => l.code == normalized);
    if (match.isNotEmpty) return match.first.mlKitLang;
    return TranslateLanguage.english;
  }

  static String defaultTargetFor(String sourceLang) {
    return sourceLang.toLowerCase().startsWith('vi') ? 'en' : 'vi';
  }

  Future<bool> isModelDownloaded(String langCode) async {
    final lang = resolveLanguage(langCode);
    return _modelManager.isModelDownloaded(lang.bcpCode);
  }

  Future<void> ensureModelsDownloaded({
    required String sourceLang,
    required String targetLang,
  }) async {
    final src = resolveLanguage(sourceLang);
    final tgt = resolveLanguage(targetLang);

    if (!await _modelManager.isModelDownloaded(src.bcpCode)) {
      final ok = await _modelManager.downloadModel(src.bcpCode);
      if (!ok) {
        throw Exception('Không thể tải gói ngôn ngữ nguồn ($sourceLang).');
      }
    }
    if (!await _modelManager.isModelDownloaded(tgt.bcpCode)) {
      final ok = await _modelManager.downloadModel(tgt.bcpCode);
      if (!ok) {
        throw Exception('Không thể tải gói ngôn ngữ đích ($targetLang).');
      }
    }
  }

  Future<String> translate({
    required String text,
    required String sourceLang,
    required String targetLang,
  }) async {
    if (text.trim().isEmpty) return '';
    if (sourceLang == targetLang) return text;

    await ensureModelsDownloaded(
      sourceLang: sourceLang,
      targetLang: targetLang,
    );

    final key = '${sourceLang}_$targetLang';
    final translator = _translators.putIfAbsent(
      key,
      () => OnDeviceTranslator(
        sourceLanguage: resolveLanguage(sourceLang),
        targetLanguage: resolveLanguage(targetLang),
      ),
    );

    return translator.translateText(text);
  }

  Future<void> dispose() async {
    for (final translator in _translators.values) {
      await translator.close();
    }
    _translators.clear();
  }
}
