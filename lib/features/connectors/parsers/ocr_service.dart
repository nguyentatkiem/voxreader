import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart' as pdfx;

import '../../../core/models/document_models.dart';
import '../../../core/utils/sentence_splitter.dart';

/// On-device offline OCR powered by Google ML Kit Text Recognition.
/// Used both for scanned (image-only) PDFs and direct photos of book pages.
class OcrService {
  final TextRecognizer _recognizer;

  OcrService({TextRecognizer? recognizer})
      : _recognizer =
            recognizer ?? TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> recognizeImageFile(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognized = await _recognizer.processImage(inputImage);

    final blocks = recognized.blocks
        .map((b) => b.text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((t) => t.isNotEmpty)
        .toList();

    return blocks.join('\n\n');
  }

  /// Imports a single photo of a book page (JPG/PNG) as a readable document.
  Future<ParsedBook> parseImageAsBook(String imagePath) async {
    final extracted = await recognizeImageFile(imagePath);
    final paragraphs = extracted
        .split(RegExp(r'\n\s*\n+'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    if (paragraphs.isEmpty) {
      throw const FormatException('Không nhận diện được chữ trong ảnh này.');
    }

    final language = SentenceSplitter.detectLanguage(paragraphs.take(5).join(' '));

    return ParsedBook(
      title: p.basenameWithoutExtension(imagePath),
      author: 'Quét ảnh OCR',
      sourceType: DocumentSourceType.image,
      sourceRef: imagePath,
      language: language,
      chapters: [
        ParsedChapter(title: 'Nội dung quét OCR', paragraphs: paragraphs),
      ],
    );
  }

  /// Renders pages of a scanned PDF to temporary PNGs and runs offline OCR.
  Future<List<ParsedChapter>> ocrScannedPdf(
    String pdfPath, {
    int pagesPerSection = 10,
    int maxPages = 50,
  }) async {
    final pdfDoc = await pdfx.PdfDocument.openFile(pdfPath);
    final tempDir = await getTemporaryDirectory();
    final chapters = <ParsedChapter>[];

    try {
      final totalPages = pdfDoc.pagesCount.clamp(0, maxPages);

      for (var start = 1; start <= totalPages; start += pagesPerSection) {
        final end = (start + pagesPerSection - 1).clamp(1, totalPages);
        final sectionParagraphs = <String>[];

        for (var pageNum = start; pageNum <= end; pageNum++) {
          final page = await pdfDoc.getPage(pageNum);
          try {
            final pageImage = await page.render(
              width: page.width * 2,
              height: page.height * 2,
              format: pdfx.PdfPageImageFormat.png,
              backgroundColor: '#FFFFFF',
            );
            if (pageImage == null) continue;

            final tempFile = File(
              p.join(tempDir.path, 'ocr_page_$pageNum.png'),
            );
            await tempFile.writeAsBytes(pageImage.bytes, flush: true);

            try {
              final text = await recognizeImageFile(tempFile.path);
              final pageParagraphs = text
                  .split(RegExp(r'\n\s*\n+'))
                  .map((s) => s.trim())
                  .where((s) => s.length > 1);
              sectionParagraphs.addAll(pageParagraphs);
            } finally {
              if (await tempFile.exists()) {
                await tempFile.delete();
              }
            }
          } finally {
            await page.close();
          }
        }

        if (sectionParagraphs.isNotEmpty) {
          chapters.add(
            ParsedChapter(
              title: 'OCR Trang $start – $end',
              paragraphs: sectionParagraphs,
            ),
          );
        }
      }
    } finally {
      await pdfDoc.close();
    }

    return chapters;
  }

  Future<void> dispose() async {
    await _recognizer.close();
  }
}
