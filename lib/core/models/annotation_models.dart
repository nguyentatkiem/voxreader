import 'document_models.dart';

enum HighlightColor {
  yellow(0xFFFFF59D, 'Vàng'),
  green(0xFFC8E6C9, 'Xanh lá'),
  blue(0xFFBBDEFB, 'Xanh dương'),
  pink(0xFFF8BBD0, 'Hồng');

  final int argb;
  final String label;

  const HighlightColor(this.argb, this.label);

  static HighlightColor fromName(String? name) {
    return HighlightColor.values.firstWhere(
      (c) => c.name == name,
      orElse: () => HighlightColor.yellow,
    );
  }
}

class BookAnnotation {
  final String id;
  final String documentId;
  final int chapterIndex;
  final int sentenceIndex;
  final String quoteText;
  final String noteText;
  final HighlightColor color;
  final bool isBookmark;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BookAnnotation({
    required this.id,
    required this.documentId,
    required this.chapterIndex,
    required this.sentenceIndex,
    required this.quoteText,
    this.noteText = '',
    this.color = HighlightColor.yellow,
    this.isBookmark = false,
    required this.createdAt,
    required this.updatedAt,
  });

  BookAnnotation copyWith({
    String? noteText,
    HighlightColor? color,
    bool? isBookmark,
    DateTime? updatedAt,
  }) {
    return BookAnnotation(
      id: id,
      documentId: documentId,
      chapterIndex: chapterIndex,
      sentenceIndex: sentenceIndex,
      quoteText: quoteText,
      noteText: noteText ?? this.noteText,
      color: color ?? this.color,
      isBookmark: isBookmark ?? this.isBookmark,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'document_id': documentId,
      'chapter_index': chapterIndex,
      'sentence_index': sentenceIndex,
      'quote_text': quoteText,
      'note_text': noteText,
      'color_name': color.name,
      'is_bookmark': isBookmark ? 1 : 0,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory BookAnnotation.fromMap(Map<String, Object?> map) {
    return BookAnnotation(
      id: map['id'] as String,
      documentId: map['document_id'] as String,
      chapterIndex: map['chapter_index'] as int,
      sentenceIndex: map['sentence_index'] as int,
      quoteText: map['quote_text'] as String,
      noteText: (map['note_text'] as String?) ?? '',
      color: HighlightColor.fromName(map['color_name'] as String?),
      isBookmark: (map['is_bookmark'] as int? ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
    );
  }
}

/// Formats all highlights and notes of a book into clean Markdown for sharing or export.
class MarkdownNoteExporter {
  static String export({
    required BookDocument document,
    required List<BookChapter> chapters,
    required List<BookAnnotation> annotations,
  }) {
    final chapterMap = {
      for (final ch in chapters) ch.chapterIndex: ch.title,
    };

    final sorted = [...annotations]
      ..sort((a, b) {
        final cmp = a.chapterIndex.compareTo(b.chapterIndex);
        if (cmp != 0) return cmp;
        return a.sentenceIndex.compareTo(b.sentenceIndex);
      });

    final buf = StringBuffer()
      ..writeln('# ${document.title}')
      ..writeln('_Tác giả: ${document.author} • Nguồn: ${document.sourceType.label}_')
      ..writeln();

    if (sorted.isEmpty) {
      buf.writeln('_Chưa có ghi chú hay đánh dấu nào._');
      return buf.toString();
    }

    int? lastChapter;
    for (final item in sorted) {
      if (lastChapter != item.chapterIndex) {
        lastChapter = item.chapterIndex;
        final chTitle =
            chapterMap[item.chapterIndex] ?? 'Chương ${item.chapterIndex + 1}';
        buf
          ..writeln('## $chTitle')
          ..writeln();
      }

      final badge = item.isBookmark ? '[Bookmark]' : '[${item.color.label}]';
      buf.writeln('> ${item.quoteText}');
      buf.writeln();
      if (item.noteText.trim().isNotEmpty) {
        buf.writeln('- **$badge Ghi chú:** ${item.noteText.trim()}');
      } else {
        buf.writeln('- **$badge** (Câu #${item.sentenceIndex + 1})');
      }
      buf.writeln();
    }

    return buf.toString().trimRight();
  }
}
