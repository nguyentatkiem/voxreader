import 'package:flutter_test/flutter_test.dart';
import 'package:voxreader/core/models/annotation_models.dart';
import 'package:voxreader/core/models/document_models.dart';
import 'package:voxreader/core/translation/offline_translation_service.dart';
import 'package:voxreader/features/connectors/web_parser/share_intent_service.dart';

void main() {
  group('MarkdownNoteExporter', () {
    test('exports chapter-grouped highlights and notes to clean Markdown', () {
      final now = DateTime(2026, 12, 17);
      final doc = BookDocument(
        id: 'doc-1',
        title: 'Sách Mẫu',
        author: 'Tác giả A',
        sourceType: DocumentSourceType.epub,
        sourceRef: '/books/sample.epub',
        totalChapters: 2,
        totalSentences: 10,
        createdAt: now,
        lastOpenedAt: now,
      );

      const chapters = [
        BookChapter(documentId: 'doc-1', chapterIndex: 0, title: 'Chương 1'),
        BookChapter(documentId: 'doc-1', chapterIndex: 1, title: 'Chương 2'),
      ];

      final annotations = [
        BookAnnotation(
          id: 'a-2',
          documentId: 'doc-1',
          chapterIndex: 1,
          sentenceIndex: 0,
          quoteText: 'Câu hay ở chương 2.',
          isBookmark: true,
          createdAt: now,
          updatedAt: now,
        ),
        BookAnnotation(
          id: 'a-1',
          documentId: 'doc-1',
          chapterIndex: 0,
          sentenceIndex: 2,
          quoteText: 'Đọc sách mỗi ngày giúp mở rộng tư duy.',
          noteText: 'Áp dụng thói quen đọc 30 phút buổi sáng.',
          color: HighlightColor.green,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final md = MarkdownNoteExporter.export(
        document: doc,
        chapters: chapters,
        annotations: annotations,
      );

      expect(md, contains('# Sách Mẫu'));
      expect(md, contains('## Chương 1'));
      expect(md, contains('> Đọc sách mỗi ngày giúp mở rộng tư duy.'));
      expect(md, contains('**[Xanh lá] Ghi chú:** Áp dụng thói quen đọc 30 phút buổi sáng.'));
      expect(md, contains('## Chương 2'));
      expect(md, contains('**[Bookmark]** (Câu #1)'));
      expect(md.indexOf('## Chương 1'), lessThan(md.indexOf('## Chương 2')));
    });
  });

  group('BookAnnotation serialization', () {
    test('round-trips toMap and fromMap accurately', () {
      final now = DateTime(2026, 12, 17, 10, 30);
      final original = BookAnnotation(
        id: 'ann-1',
        documentId: 'doc-1',
        chapterIndex: 2,
        sentenceIndex: 5,
        quoteText: 'Nội dung câu trích dẫn.',
        noteText: 'Ghi chú quan trọng',
        color: HighlightColor.blue,
        isBookmark: true,
        createdAt: now,
        updatedAt: now,
      );

      final restored = BookAnnotation.fromMap(original.toMap());
      expect(restored.id, original.id);
      expect(restored.color, HighlightColor.blue);
      expect(restored.isBookmark, true);
      expect(restored.noteText, 'Ghi chú quan trọng');
    });
  });

  group('ShareIntentService.extractFirstUrl', () {
    test('extracts URL from shared browser text', () {
      expect(
        ShareIntentService.extractFirstUrl(
          'Bài viết hay: https://vnexpress.net/cong-nghe-123.html xem ngay',
        ),
        'https://vnexpress.net/cong-nghe-123.html',
      );
      expect(ShareIntentService.extractFirstUrl('không có link ở đây'), isNull);
    });
  });

  group('OfflineTranslationService helpers', () {
    test('picks sensible default target language', () {
      expect(OfflineTranslationService.defaultTargetFor('en'), 'vi');
      expect(OfflineTranslationService.defaultTargetFor('vi'), 'en');
    });
  });
}
