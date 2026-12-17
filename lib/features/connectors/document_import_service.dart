import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../core/database/app_database.dart';
import '../../core/models/document_models.dart';
import 'parsers/epub_parser.dart';
import 'parsers/ocr_service.dart';
import 'parsers/pdf_parser.dart';
import 'parsers/txt_parser.dart';
import 'web_parser/web_article_parser.dart';

class DocumentImportService {
  final AppDatabase _db;
  final EpubParser _epubParser;
  final PdfParser _pdfParser;
  final TxtParser _txtParser;
  final OcrService _ocrService;
  final WebArticleParser _webParser;

  DocumentImportService({
    AppDatabase? db,
    EpubParser? epubParser,
    PdfParser? pdfParser,
    TxtParser? txtParser,
    OcrService? ocrService,
    WebArticleParser? webParser,
  })  : _db = db ?? AppDatabase.instance,
        _epubParser = epubParser ?? EpubParser(),
        _pdfParser = pdfParser ?? PdfParser(),
        _txtParser = txtParser ?? TxtParser(),
        _ocrService = ocrService ?? OcrService(),
        _webParser = webParser ?? WebArticleParser();

  /// Opens native file picker for EPUB, PDF, TXT, and book page images (OCR).
  Future<BookDocument?> pickAndImportFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['epub', 'pdf', 'txt', 'jpg', 'jpeg', 'png'],
    );
    if (result == null || result.files.isEmpty) return null;

    final filePath = result.files.single.path;
    if (filePath == null) return null;

    return importLocalFile(filePath);
  }

  Future<BookDocument> importLocalFile(
    String filePath, {
    DocumentSourceType? overrideSourceType,
    String? overrideTitle,
  }) async {
    final ext = p.extension(filePath).toLowerCase();
    late final ParsedBook parsed;

    switch (ext) {
      case '.epub':
        parsed = await _epubParser.parseFile(filePath);
        break;
      case '.pdf':
        parsed = await _pdfParser.parseFile(filePath);
        break;
      case '.txt':
        parsed = await _txtParser.parseFile(filePath);
        break;
      case '.jpg':
      case '.jpeg':
      case '.png':
        parsed = await _ocrService.parseImageAsBook(filePath);
        break;
      default:
        throw UnsupportedError('Định dạng $ext chưa được hỗ trợ.');
    }

    final finalBook = (overrideSourceType != null || overrideTitle != null)
        ? ParsedBook(
            title: overrideTitle ?? parsed.title,
            author: parsed.author,
            sourceType: overrideSourceType ?? parsed.sourceType,
            sourceRef: parsed.sourceRef,
            language: parsed.language,
            chapters: parsed.chapters,
          )
        : parsed;

    return _db.insertParsedBook(finalBook);
  }

  Future<BookDocument> importWebUrl(String url) async {
    final parsed = await _webParser.parseUrl(url);
    return _db.insertParsedBook(parsed);
  }
}
