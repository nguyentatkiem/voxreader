import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio/reader_audio_controller.dart';
import 'database/app_database.dart';
import 'models/collection_models.dart';
import 'models/document_models.dart';
import 'tts/vieneu_nano_engine.dart';
import 'tts/voice_pack.dart';
import 'tts/voice_pack_manager.dart';
import '../features/connectors/document_import_service.dart';

final audioHandlerProvider = Provider<VoxAudioHandler?>((ref) => null);

final voicePackManagerProvider = Provider<VoicePackManager>(
  (ref) => VoicePackManager(),
);

final vieNeuNanoEngineProvider = Provider<VieNeuNanoOfflineEngine>(
  (ref) => VieNeuNanoOfflineEngine(),
);

final documentImportServiceProvider = Provider<DocumentImportService>(
  (ref) => DocumentImportService(),
);

final readerAudioProvider =
    StateNotifierProvider<ReaderAudioController, ReaderPlaybackState>((ref) {
  final handler = ref.watch(audioHandlerProvider);
  final voiceManager = ref.watch(voicePackManagerProvider);
  final vieNeuNanoEngine = ref.watch(vieNeuNanoEngineProvider);
  return ReaderAudioController(
    voiceManager: voiceManager,
    vieNeuNanoEngine: vieNeuNanoEngine,
    audioHandler: handler,
  );
});

class VieNeuNanoDownloadState {
  final bool isLoading;
  final bool isInstalled;
  final bool isDownloading;
  final double progress;
  final String statusText;
  final String? errorMessage;
  final List<VoicePack> voices;

  const VieNeuNanoDownloadState({
    this.isLoading = true,
    this.isInstalled = false,
    this.isDownloading = false,
    this.progress = 0.0,
    this.statusText = '',
    this.errorMessage,
    this.voices = const [],
  });

  VieNeuNanoDownloadState copyWith({
    bool? isLoading,
    bool? isInstalled,
    bool? isDownloading,
    double? progress,
    String? statusText,
    String? errorMessage,
    bool clearError = false,
    List<VoicePack>? voices,
  }) {
    return VieNeuNanoDownloadState(
      isLoading: isLoading ?? this.isLoading,
      isInstalled: isInstalled ?? this.isInstalled,
      isDownloading: isDownloading ?? this.isDownloading,
      progress: progress ?? this.progress,
      statusText: statusText ?? this.statusText,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      voices: voices ?? this.voices,
    );
  }
}

class VieNeuNanoDownloadNotifier
    extends StateNotifier<VieNeuNanoDownloadState> {
  final VieNeuNanoOfflineEngine _engine;
  final Ref _ref;
  bool _startedAutoCheck = false;

  VieNeuNanoDownloadNotifier(this._engine, this._ref)
      : super(const VieNeuNanoDownloadState());

  /// Called once when the app opens: loads presets and automatically downloads
  /// the offline 11-voice VieNeu Nano pack if it is not yet installed.
  Future<void> initAndAutoDownload() async {
    if (_startedAutoCheck) return;
    _startedAutoCheck = true;

    final voices = await _engine.loadPresetVoicePacks();
    final installed = await _engine.isModelInstalled();

    state = state.copyWith(
      isLoading: false,
      isInstalled: installed,
      voices: voices,
      clearError: true,
    );

    if (!installed) {
      await downloadModel();
    } else {
      await _activateDefaultVieNeuIfUsingNative(voices);
    }
  }

  Future<void> downloadModel() async {
    if (state.isDownloading) return;
    state = state.copyWith(
      isDownloading: true,
      progress: 0.01,
      statusText: 'Đang chuẩn bị tải 11 giọng Việt Offline...',
      clearError: true,
    );

    try {
      await _engine.downloadModel(
        onProgress: (progress, status) {
          state = state.copyWith(
            progress: progress,
            statusText: status,
          );
        },
      );
      final voices = state.voices.isNotEmpty
          ? state.voices
          : await _engine.loadPresetVoicePacks();
      state = state.copyWith(
        isInstalled: true,
        isDownloading: false,
        progress: 1.0,
        statusText: 'Đã sẵn sàng 11 giọng Việt Offline!',
        voices: voices,
      );
      await _activateDefaultVieNeuIfUsingNative(voices);
    } catch (e) {
      state = state.copyWith(
        isDownloading: false,
        errorMessage: 'Không thể tải gói giọng offline: $e',
      );
    }
  }

  Future<void> deleteModel() async {
    await _engine.deleteModel();
    state = state.copyWith(
      isInstalled: false,
      isDownloading: false,
      progress: 0.0,
      statusText: '',
      clearError: true,
    );
    if (_ref.read(readerAudioProvider).activeVoice.isVieNeuNano) {
      await _ref
          .read(readerAudioProvider.notifier)
          .setActiveVoice(VoiceCatalog.all.first);
    }
  }

  Future<void> _activateDefaultVieNeuIfUsingNative(
    List<VoicePack> voices,
  ) async {
    if (voices.isEmpty) return;
    final active = _ref.read(readerAudioProvider).activeVoice;
    if (active.isBuiltIn) {
      final preferred = voices.firstWhere(
        (v) => v.remoteVoiceName == 'Mai Anh',
        orElse: () => voices.first,
      );
      await _ref.read(readerAudioProvider.notifier).setActiveVoice(preferred);
    }
  }
}

final vieNeuNanoDownloadProvider = StateNotifierProvider<
    VieNeuNanoDownloadNotifier, VieNeuNanoDownloadState>(
  (ref) => VieNeuNanoDownloadNotifier(
    ref.watch(vieNeuNanoEngineProvider),
    ref,
  ),
);

class LibraryNotifier extends StateNotifier<AsyncValue<List<BookDocument>>> {
  final AppDatabase _db;
  final DocumentImportService _importer;

  LibraryNotifier(this._db, this._importer)
      : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final docs = await _db.getAllDocuments();
      state = AsyncValue.data(docs);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<BookDocument?> importFile() async {
    final doc = await _importer.pickAndImportFile();
    if (doc != null) {
      await refresh();
    }
    return doc;
  }

  Future<BookDocument> importWebUrl(String url) async {
    final doc = await _importer.importWebUrl(url);
    await refresh();
    return doc;
  }

  Future<void> updateCategory(String documentId, String category) async {
    await _db.updateDocumentCategory(documentId, category);
    await refresh();
  }

  Future<void> deleteDocument(String id) async {
    await _db.deleteDocument(id);
    await refresh();
  }
}

final libraryProvider =
    StateNotifierProvider<LibraryNotifier, AsyncValue<List<BookDocument>>>(
  (ref) => LibraryNotifier(
    AppDatabase.instance,
    ref.watch(documentImportServiceProvider),
  ),
);

class CollectionsNotifier
    extends StateNotifier<AsyncValue<List<BookCollection>>> {
  final AppDatabase _db;

  CollectionsNotifier(this._db) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final items = await _db.getAllCollections();
      state = AsyncValue.data(items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> createCollection({
    required String name,
    String description = '',
    String iconName = 'folder',
    int colorArgb = 0xFF1565C0,
  }) async {
    await _db.createCollection(
      name: name,
      description: description,
      iconName: iconName,
      colorArgb: colorArgb,
    );
    await refresh();
  }

  Future<void> deleteCollection(String id) async {
    await _db.deleteCollection(id);
    await refresh();
  }

  Future<void> addBook(String collectionId, String documentId) async {
    await _db.addBookToCollection(collectionId, documentId);
    await refresh();
  }

  Future<void> removeBook(String collectionId, String documentId) async {
    await _db.removeBookFromCollection(collectionId, documentId);
    await refresh();
  }
}

final collectionsProvider = StateNotifierProvider<CollectionsNotifier,
    AsyncValue<List<BookCollection>>>(
  (ref) => CollectionsNotifier(AppDatabase.instance),
);
