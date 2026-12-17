import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio/reader_audio_controller.dart';
import 'database/app_database.dart';
import 'models/collection_models.dart';
import 'models/document_models.dart';
import 'tts/vieneu_nano_engine.dart';
import 'tts/vieneu_tts_engine.dart';
import 'tts/voice_pack_manager.dart';
import '../features/connectors/document_import_service.dart';

final audioHandlerProvider = Provider<VoxAudioHandler?>((ref) => null);

final voicePackManagerProvider = Provider<VoicePackManager>(
  (ref) => VoicePackManager(),
);

final vieNeuTtsEngineProvider = Provider<VieNeuTtsEngine>(
  (ref) => VieNeuTtsEngine(),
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
  final vieNeuEngine = ref.watch(vieNeuTtsEngineProvider);
  final vieNeuNanoEngine = ref.watch(vieNeuNanoEngineProvider);
  return ReaderAudioController(
    voiceManager: voiceManager,
    vieNeuEngine: vieNeuEngine,
    vieNeuNanoEngine: vieNeuNanoEngine,
    audioHandler: handler,
  );
});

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
