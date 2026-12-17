import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../../core/models/document_models.dart';
import '../../../core/utils/sentence_splitter.dart';
import 'ocr_service.dart';

class PdfParser {
  static const int _pagesPerSection = 10;
  final OcrService _ocrService;

  PdfParser({OcrService? ocrService})
      : _ocrService = ocrService ?? OcrService();

  Future<ParsedBook> parseFile(String filePath) async {
    final bytes = await File(filePath).readAsBytes();
    final pdfDoc = PdfDocument(inputBytes: bytes);

    try {
      final info = pdfDoc.documentInformation;
      final title = info.title.trim().isNotEmpty
          ? info.title.trim()
          : p.basenameWithoutExtension(filePath);
      final author = info.author.trim().isNotEmpty
          ? info.author.trim()
          : 'Tài liệu PDF';

      final extractor = PdfTextExtractor(pdfDoc);
      final pageCount = pdfDoc.pages.count;
      final chapters = <ParsedChapter>[];

      for (var startPage = 0; startPage < pageCount; startPage += _pagesPerSection) {
        final endPage = (startPage + _pagesPerSection - 1).clamp(0, pageCount - 1);
        final sectionParagraphs = <String>[];

        for (var pageIdx = startPage; pageIdx <= endPage; pageIdx++) {
          final rawPageText = extractor.extractText(
            startPageIndex: pageIdx,
            endPageIndex: pageIdx,
          );
          final cleanedParagraphs = _cleanPdfPageText(rawPageText);
          sectionParagraphs.addAll(cleanedParagraphs);
        }

        if (sectionParagraphs.isNotEmpty) {
          final label = pageCount <= _pagesPerSection
              ? 'Nội dung chính'
              : 'Trang ${startPage + 1} – ${endPage + 1}';
          chapters.add(
            ParsedChapter(title: label, paragraphs: sectionParagraphs),
          );
        }
      }

      if (chapters.isEmpty) {
        // Fallback to offline OCR for scanned image-only PDFs
        final ocrChapters = await _ocrService.ocrScannedPdf(
          filePath,
          pagesPerSection: _pagesPerSection,
        );
        if (ocrChapters.isEmpty) {
          throw const FormatException(
            'Không thể trích xuất văn bản từ file PDF này (kể cả bằng OCR).',
          );
        }
        chapters.addAll(ocrChapters);
      }

      final sample = chapters.first.paragraphs.take(5).join(' ');
      final language = SentenceSplitter.detectLanguage(sample);

      return ParsedBook(
        title: title,
        author: author,
        sourceType: DocumentSourceType.pdf,
        sourceRef: filePath,
        language: language,
        chapters: chapters,
      );
    } finally {
      pdfDoc.dispose();
    }
  }

  /// Cleans PDF artifacts: removes standalone page numbers and joins soft line breaks.
  List<String> _cleanPdfPageText(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized.split('\n');

    final paragraphs = <String>[];
    final current = StringBuffer();

    for (final rawLine in lines) {
      final line = rawLine.trim();

      // Blank line -> flush paragraph
      if (line.isEmpty) {
        if (current.isNotEmpty) {
          paragraphs.add(current.toString().trim());
          current.clear();
        }
        continue;
      }

      // Skip standalone page numbers (e.g., "12", "- 12 -", "Trang 12", "Page 12")
      if (RegExp(r'^[-–—\s]*(trang|page)?\s*\d+\s*[-–—\s]*$', caseSensitive: false)
          .hasMatch(line)) {
        continue;
      }

      if (current.isEmpty) {
        current.write(line);
      } else {
        final prev = current.toString();
        // Join hyphenated words broken across lines (e.g., "transla-" + "tion")
        if (prev.endsWith('-') && !prev.endsWith(' -')) {
          final trimmedPrev = prev.substring(0, prev.length - 1);
          current
            ..clear()
            ..write(trimmedPrev)
            ..write(line);
        } else {
          current
            ..write(' ')
            ..write(line);
        }
      }
    }

    if (current.isNotEmpty) {
      paragraphs.add(current.toString().trim());
    }

    return paragraphs.where((p) => p.length > 1).toList();
  }
}
