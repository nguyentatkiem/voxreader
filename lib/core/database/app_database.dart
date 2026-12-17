import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/annotation_models.dart';
import '../models/collection_models.dart';
import '../models/document_models.dart';
import '../utils/sentence_splitter.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _dbName = 'voxreader.db';
  static const _dbVersion = 3;
  final _uuid = const Uuid();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createPhase2Tables(db);
    }
    if (oldVersion < 3) {
      try {
        await db.execute(
          "ALTER TABLE documents ADD COLUMN category TEXT NOT NULL DEFAULT 'Tài liệu'",
        );
      } catch (_) {
        // Column may already exist on fresh installs
      }
      await _createCollectionsTables(db);
    }
  }

  Future<void> _createCollectionsTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS collections (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        icon_name TEXT NOT NULL DEFAULT 'folder',
        color_argb INTEGER NOT NULL DEFAULT 4279592384,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS collection_books (
        collection_id TEXT NOT NULL,
        document_id TEXT NOT NULL,
        added_at INTEGER NOT NULL,
        PRIMARY KEY (collection_id, document_id),
        FOREIGN KEY (collection_id) REFERENCES collections (id) ON DELETE CASCADE,
        FOREIGN KEY (document_id) REFERENCES documents (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createPhase2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS annotations (
        id TEXT PRIMARY KEY,
        document_id TEXT NOT NULL,
        chapter_index INTEGER NOT NULL,
        sentence_index INTEGER NOT NULL,
        quote_text TEXT NOT NULL,
        note_text TEXT NOT NULL DEFAULT '',
        color_name TEXT NOT NULL DEFAULT 'yellow',
        is_bookmark INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (document_id) REFERENCES documents (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sentence_translations (
        document_id TEXT NOT NULL,
        chapter_index INTEGER NOT NULL,
        sentence_index INTEGER NOT NULL,
        target_lang TEXT NOT NULL,
        translated_text TEXT NOT NULL,
        PRIMARY KEY (document_id, chapter_index, sentence_index, target_lang),
        FOREIGN KEY (document_id) REFERENCES documents (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_annotations_doc ON annotations (document_id, chapter_index, sentence_index)',
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE documents (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        author TEXT NOT NULL,
        source_type TEXT NOT NULL,
        source_ref TEXT NOT NULL,
        language TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Tài liệu',
        total_chapters INTEGER NOT NULL,
        total_sentences INTEGER NOT NULL,
        current_chapter_index INTEGER NOT NULL DEFAULT 0,
        current_sentence_index INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        last_opened_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE chapters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        document_id TEXT NOT NULL,
        chapter_index INTEGER NOT NULL,
        title TEXT NOT NULL,
        FOREIGN KEY (document_id) REFERENCES documents (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE sentences (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        document_id TEXT NOT NULL,
        chapter_index INTEGER NOT NULL,
        paragraph_index INTEGER NOT NULL,
        sentence_index INTEGER NOT NULL,
        text TEXT NOT NULL,
        FOREIGN KEY (document_id) REFERENCES documents (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_chapters_doc ON chapters (document_id, chapter_index)',
    );
    await db.execute(
      'CREATE INDEX idx_sentences_doc_ch ON sentences (document_id, chapter_index, sentence_index)',
    );

    await _createPhase2Tables(db);
    await _createCollectionsTables(db);
  }

  /// Inserts a parsed book into SQLite, splitting every paragraph into sentences.
  Future<BookDocument> insertParsedBook(ParsedBook parsed) async {
    final db = await database;
    final docId = _uuid.v4();
    final now = DateTime.now();

    final chaptersToInsert = <BookChapter>[];
    final sentencesToInsert = <BookSentence>[];

    var totalSentences = 0;

    for (var chIdx = 0; chIdx < parsed.chapters.length; chIdx++) {
      final ch = parsed.chapters[chIdx];
      chaptersToInsert.add(
        BookChapter(
          documentId: docId,
          chapterIndex: chIdx,
          title: ch.title.isEmpty ? 'Chương ${chIdx + 1}' : ch.title,
        ),
      );

      var sentenceIdxInChapter = 0;
      for (var pIdx = 0; pIdx < ch.paragraphs.length; pIdx++) {
        final sentences = SentenceSplitter.splitParagraph(ch.paragraphs[pIdx]);
        for (final text in sentences) {
          sentencesToInsert.add(
            BookSentence(
              documentId: docId,
              chapterIndex: chIdx,
              paragraphIndex: pIdx,
              sentenceIndex: sentenceIdxInChapter,
              text: text,
            ),
          );
          sentenceIdxInChapter++;
          totalSentences++;
        }
      }
    }

    final document = BookDocument(
      id: docId,
      title: parsed.title,
      author: parsed.author,
      sourceType: parsed.sourceType,
      sourceRef: parsed.sourceRef,
      language: parsed.language,
      category: BookCategories.defaultForSource(parsed.sourceType.name),
      totalChapters: chaptersToInsert.length,
      totalSentences: totalSentences,
      createdAt: now,
      lastOpenedAt: now,
    );

    await db.transaction((txn) async {
      await txn.insert('documents', document.toMap());
      final batch = txn.batch();
      for (final ch in chaptersToInsert) {
        batch.insert('chapters', ch.toMap());
      }
      for (final s in sentencesToInsert) {
        batch.insert('sentences', s.toMap());
      }
      await batch.commit(noResult: true);
    });

    return document;
  }

  Future<List<BookDocument>> getAllDocuments() async {
    final db = await database;
    final rows = await db.query(
      'documents',
      orderBy: 'last_opened_at DESC',
    );
    return rows.map(BookDocument.fromMap).toList();
  }

  Future<BookDocument?> getDocumentById(String id) async {
    final db = await database;
    final rows = await db.query(
      'documents',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return BookDocument.fromMap(rows.first);
  }

  Future<List<BookChapter>> getChapters(String documentId) async {
    final db = await database;
    final rows = await db.query(
      'chapters',
      where: 'document_id = ?',
      whereArgs: [documentId],
      orderBy: 'chapter_index ASC',
    );
    return rows.map(BookChapter.fromMap).toList();
  }

  Future<List<BookSentence>> getSentences(
    String documentId,
    int chapterIndex,
  ) async {
    final db = await database;
    final rows = await db.query(
      'sentences',
      where: 'document_id = ? AND chapter_index = ?',
      whereArgs: [documentId, chapterIndex],
      orderBy: 'sentence_index ASC',
    );
    return rows.map(BookSentence.fromMap).toList();
  }

  Future<void> updateReadingProgress({
    required String documentId,
    required int chapterIndex,
    required int sentenceIndex,
  }) async {
    final db = await database;
    await db.update(
      'documents',
      {
        'current_chapter_index': chapterIndex,
        'current_sentence_index': sentenceIndex,
        'last_opened_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [documentId],
    );
  }

  Future<void> deleteDocument(String documentId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'sentences',
        where: 'document_id = ?',
        whereArgs: [documentId],
      );
      await txn.delete(
        'chapters',
        where: 'document_id = ?',
        whereArgs: [documentId],
      );
      await txn.delete(
        'annotations',
        where: 'document_id = ?',
        whereArgs: [documentId],
      );
      await txn.delete(
        'sentence_translations',
        where: 'document_id = ?',
        whereArgs: [documentId],
      );
      await txn.delete(
        'collection_books',
        where: 'document_id = ?',
        whereArgs: [documentId],
      );
      await txn.delete(
        'documents',
        where: 'id = ?',
        whereArgs: [documentId],
      );
    });
  }

  // --- Categories & Collections ---

  Future<void> updateDocumentCategory(
    String documentId,
    String category,
  ) async {
    final db = await database;
    await db.update(
      'documents',
      {'category': category},
      where: 'id = ?',
      whereArgs: [documentId],
    );
  }

  Future<void> seedDefaultCollectionsIfEmpty() async {
    final existing = await getAllCollections();
    if (existing.isNotEmpty) return;

    await createCollection(
      name: 'Yêu thích',
      description: 'Những cuốn sách & bài viết nghe lại nhiều nhất',
      iconName: 'favorite',
      colorArgb: 0xFF1565C0,
    );
    await createCollection(
      name: 'Nghe trước khi ngủ',
      description: 'Danh sách sách nhẹ nhàng, thư giãn buổi tối',
      iconName: 'bedtime',
      colorArgb: 0xFF0277BD,
    );
  }

  Future<List<BookCollection>> getAllCollections() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT c.*, COUNT(cb.document_id) AS book_count
      FROM collections c
      LEFT JOIN collection_books cb ON c.id = cb.collection_id
      GROUP BY c.id
      ORDER BY c.created_at ASC
    ''');
    return rows.map(BookCollection.fromMap).toList();
  }

  Future<BookCollection> createCollection({
    required String name,
    String description = '',
    String iconName = 'folder',
    int colorArgb = 0xFF1565C0,
  }) async {
    final db = await database;
    final collection = BookCollection(
      id: _uuid.v4(),
      name: name.trim(),
      description: description.trim(),
      iconName: iconName,
      colorArgb: colorArgb,
      createdAt: DateTime.now(),
    );
    await db.insert('collections', collection.toMap());
    return collection;
  }

  Future<void> deleteCollection(String collectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'collection_books',
        where: 'collection_id = ?',
        whereArgs: [collectionId],
      );
      await txn.delete(
        'collections',
        where: 'id = ?',
        whereArgs: [collectionId],
      );
    });
  }

  Future<void> addBookToCollection(
    String collectionId,
    String documentId,
  ) async {
    final db = await database;
    await db.insert(
      'collection_books',
      {
        'collection_id': collectionId,
        'document_id': documentId,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeBookFromCollection(
    String collectionId,
    String documentId,
  ) async {
    final db = await database;
    await db.delete(
      'collection_books',
      where: 'collection_id = ? AND document_id = ?',
      whereArgs: [collectionId, documentId],
    );
  }

  Future<List<BookDocument>> getBooksInCollection(String collectionId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT d.*
      FROM documents d
      INNER JOIN collection_books cb ON d.id = cb.document_id
      WHERE cb.collection_id = ?
      ORDER BY cb.added_at DESC
    ''', [collectionId]);
    return rows.map(BookDocument.fromMap).toList();
  }

  Future<Set<String>> getCollectionIdsForBook(String documentId) async {
    final db = await database;
    final rows = await db.query(
      'collection_books',
      columns: ['collection_id'],
      where: 'document_id = ?',
      whereArgs: [documentId],
    );
    return rows.map((r) => r['collection_id'] as String).toSet();
  }

  // --- Phase 2: Annotations (Highlight, Note, Bookmark) ---

  Future<BookAnnotation> upsertAnnotation({
    String? existingId,
    required String documentId,
    required int chapterIndex,
    required int sentenceIndex,
    required String quoteText,
    String noteText = '',
    HighlightColor color = HighlightColor.yellow,
    bool isBookmark = false,
  }) async {
    final db = await database;
    final now = DateTime.now();

    // Check if an annotation already exists for this sentence
    final existingRows = await db.query(
      'annotations',
      where: 'document_id = ? AND chapter_index = ? AND sentence_index = ?',
      whereArgs: [documentId, chapterIndex, sentenceIndex],
      limit: 1,
    );

    final id = existingId ??
        (existingRows.isNotEmpty
            ? existingRows.first['id'] as String
            : _uuid.v4());
    final createdAt = existingRows.isNotEmpty
        ? DateTime.fromMillisecondsSinceEpoch(
            existingRows.first['created_at'] as int,
          )
        : now;

    final annotation = BookAnnotation(
      id: id,
      documentId: documentId,
      chapterIndex: chapterIndex,
      sentenceIndex: sentenceIndex,
      quoteText: quoteText,
      noteText: noteText,
      color: color,
      isBookmark: isBookmark,
      createdAt: createdAt,
      updatedAt: now,
    );

    await db.insert(
      'annotations',
      annotation.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return annotation;
  }

  Future<List<BookAnnotation>> getAnnotationsForDocument(
    String documentId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'annotations',
      where: 'document_id = ?',
      whereArgs: [documentId],
      orderBy: 'chapter_index ASC, sentence_index ASC',
    );
    return rows.map(BookAnnotation.fromMap).toList();
  }

  Future<Map<int, BookAnnotation>> getAnnotationsForChapter(
    String documentId,
    int chapterIndex,
  ) async {
    final db = await database;
    final rows = await db.query(
      'annotations',
      where: 'document_id = ? AND chapter_index = ?',
      whereArgs: [documentId, chapterIndex],
    );
    return {
      for (final row in rows)
        row['sentence_index'] as int: BookAnnotation.fromMap(row),
    };
  }

  Future<void> deleteAnnotation(String id) async {
    final db = await database;
    await db.delete('annotations', where: 'id = ?', whereArgs: [id]);
  }

  // --- Phase 2: Offline Translation Cache ---

  Future<void> saveTranslation({
    required String documentId,
    required int chapterIndex,
    required int sentenceIndex,
    required String targetLang,
    required String translatedText,
  }) async {
    final db = await database;
    await db.insert(
      'sentence_translations',
      {
        'document_id': documentId,
        'chapter_index': chapterIndex,
        'sentence_index': sentenceIndex,
        'target_lang': targetLang,
        'translated_text': translatedText,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<int, String>> getChapterTranslations({
    required String documentId,
    required int chapterIndex,
    required String targetLang,
  }) async {
    final db = await database;
    final rows = await db.query(
      'sentence_translations',
      where: 'document_id = ? AND chapter_index = ? AND target_lang = ?',
      whereArgs: [documentId, chapterIndex, targetLang],
    );
    return {
      for (final row in rows)
        row['sentence_index'] as int: row['translated_text'] as String,
    };
  }

  /// Inserts a starter welcome book on first launch so users can test TTS immediately.
  Future<void> seedSampleBookIfEmpty() async {
    final existing = await getAllDocuments();
    if (existing.isNotEmpty) return;

    const sampleBook = ParsedBook(
      title: 'Chào mừng đến với VoxReader',
      author: 'Hướng dẫn nhanh',
      sourceType: DocumentSourceType.txt,
      sourceRef: 'bundled://welcome',
      language: 'vi',
      chapters: [
        ParsedChapter(
          title: 'Giới thiệu giọng đọc offline',
          paragraphs: [
            'Chào mừng bạn đến với VoxReader, ứng dụng đọc sách, tài liệu và bài báo web bằng giọng nói tích hợp sẵn ngay trên điện thoại.',
            'Bạn có thể bấm nút Play bên dưới để nghe thử ngay lập tức. Khi đọc, câu hiện tại sẽ tự động được tô sáng và cuộn theo nhịp đọc.',
            'Hãy thử kéo thanh tốc độ từ 0.5x đến 3.0x hoặc vào mục Kho Giọng Đọc để tải gói giọng AI Piper tiếng Việt và tiếng Anh chạy hoàn toàn offline.',
          ],
        ),
        ParsedChapter(
          title: 'Nhập sách và bài báo web',
          paragraphs: [
            'Ở màn hình Tủ sách, bạn có thể bấm nút dấu cộng để nhập file EPUB, PDF hoặc TXT từ điện thoại.',
            'Bạn cũng có thể dán bất kỳ đường link bài báo nào để ứng dụng tự động lọc sạch quảng cáo và chuyển thành sách nói trong vài giây.',
          ],
        ),
      ],
    );

    await insertParsedBook(sampleBook);
  }
}
