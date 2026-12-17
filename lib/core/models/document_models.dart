enum DocumentSourceType {
  epub,
  pdf,
  txt,
  web,
  gdrive,
  image;

  String get label {
    switch (this) {
      case DocumentSourceType.epub:
        return 'EPUB';
      case DocumentSourceType.pdf:
        return 'PDF';
      case DocumentSourceType.txt:
        return 'TXT';
      case DocumentSourceType.web:
        return 'WEB';
      case DocumentSourceType.gdrive:
        return 'DRIVE';
      case DocumentSourceType.image:
        return 'OCR';
    }
  }

  static DocumentSourceType fromString(String value) {
    return DocumentSourceType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DocumentSourceType.txt,
    );
  }
}

class BookDocument {
  final String id;
  final String title;
  final String author;
  final DocumentSourceType sourceType;
  final String sourceRef; // file path or URL
  final String language; // e.g. 'vi', 'en'
  final String category; // e.g. 'Kinh doanh', 'Công nghệ', 'Văn học'
  final int totalChapters;
  final int totalSentences;
  final int currentChapterIndex;
  final int currentSentenceIndex;
  final DateTime createdAt;
  final DateTime lastOpenedAt;

  const BookDocument({
    required this.id,
    required this.title,
    required this.author,
    required this.sourceType,
    required this.sourceRef,
    this.language = 'vi',
    this.category = 'Tài liệu',
    required this.totalChapters,
    required this.totalSentences,
    this.currentChapterIndex = 0,
    this.currentSentenceIndex = 0,
    required this.createdAt,
    required this.lastOpenedAt,
  });

  double get progressPercent {
    if (totalSentences <= 0) return 0;
    return (currentSentenceIndex / totalSentences).clamp(0.0, 1.0);
  }

  BookDocument copyWith({
    String? title,
    String? author,
    String? language,
    String? category,
    int? currentChapterIndex,
    int? currentSentenceIndex,
    DateTime? lastOpenedAt,
  }) {
    return BookDocument(
      id: id,
      title: title ?? this.title,
      author: author ?? this.author,
      sourceType: sourceType,
      sourceRef: sourceRef,
      language: language ?? this.language,
      category: category ?? this.category,
      totalChapters: totalChapters,
      totalSentences: totalSentences,
      currentChapterIndex: currentChapterIndex ?? this.currentChapterIndex,
      currentSentenceIndex: currentSentenceIndex ?? this.currentSentenceIndex,
      createdAt: createdAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'source_type': sourceType.name,
      'source_ref': sourceRef,
      'language': language,
      'category': category,
      'total_chapters': totalChapters,
      'total_sentences': totalSentences,
      'current_chapter_index': currentChapterIndex,
      'current_sentence_index': currentSentenceIndex,
      'created_at': createdAt.millisecondsSinceEpoch,
      'last_opened_at': lastOpenedAt.millisecondsSinceEpoch,
    };
  }

  factory BookDocument.fromMap(Map<String, Object?> map) {
    return BookDocument(
      id: map['id'] as String,
      title: map['title'] as String,
      author: (map['author'] as String?) ?? 'Không rõ tác giả',
      sourceType: DocumentSourceType.fromString(map['source_type'] as String),
      sourceRef: (map['source_ref'] as String?) ?? '',
      language: (map['language'] as String?) ?? 'vi',
      category: (map['category'] as String?) ?? 'Tài liệu',
      totalChapters: (map['total_chapters'] as int?) ?? 1,
      totalSentences: (map['total_sentences'] as int?) ?? 0,
      currentChapterIndex: (map['current_chapter_index'] as int?) ?? 0,
      currentSentenceIndex: (map['current_sentence_index'] as int?) ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      lastOpenedAt:
          DateTime.fromMillisecondsSinceEpoch(map['last_opened_at'] as int),
    );
  }
}

class BookChapter {
  final int? id;
  final String documentId;
  final int chapterIndex;
  final String title;

  const BookChapter({
    this.id,
    required this.documentId,
    required this.chapterIndex,
    required this.title,
  });

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'document_id': documentId,
      'chapter_index': chapterIndex,
      'title': title,
    };
  }

  factory BookChapter.fromMap(Map<String, Object?> map) {
    return BookChapter(
      id: map['id'] as int?,
      documentId: map['document_id'] as String,
      chapterIndex: map['chapter_index'] as int,
      title: map['title'] as String,
    );
  }
}

class BookSentence {
  final int? id;
  final String documentId;
  final int chapterIndex;
  final int paragraphIndex;
  final int sentenceIndex;
  final String text;

  const BookSentence({
    this.id,
    required this.documentId,
    required this.chapterIndex,
    required this.paragraphIndex,
    required this.sentenceIndex,
    required this.text,
  });

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'document_id': documentId,
      'chapter_index': chapterIndex,
      'paragraph_index': paragraphIndex,
      'sentence_index': sentenceIndex,
      'text': text,
    };
  }

  factory BookSentence.fromMap(Map<String, Object?> map) {
    return BookSentence(
      id: map['id'] as int?,
      documentId: map['document_id'] as String,
      chapterIndex: map['chapter_index'] as int,
      paragraphIndex: map['paragraph_index'] as int,
      sentenceIndex: map['sentence_index'] as int,
      text: map['text'] as String,
    );
  }
}

class ParsedChapter {
  final String title;
  final List<String> paragraphs;

  const ParsedChapter({
    required this.title,
    required this.paragraphs,
  });
}

class ParsedBook {
  final String title;
  final String author;
  final DocumentSourceType sourceType;
  final String sourceRef;
  final String language;
  final List<ParsedChapter> chapters;

  const ParsedBook({
    required this.title,
    required this.author,
    required this.sourceType,
    required this.sourceRef,
    required this.language,
    required this.chapters,
  });
}
