import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/models/document_models.dart';
import '../../../core/utils/sentence_splitter.dart';

class TxtParser {
  Future<ParsedBook> parseFile(String filePath) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    final content = utf8.decode(bytes, allowMalformed: true);
    final fileName = p.basenameWithoutExtension(filePath);

    return parseRawText(
      rawText: content,
      title: fileName,
      sourceRef: filePath,
    );
  }

  ParsedBook parseRawText({
    required String rawText,
    required String title,
    String author = 'Tài liệu TXT',
    required String sourceRef,
  }) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final paragraphs = normalized
        .split(RegExp(r'\n\s*\n+'))
        .map((p) => p.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final sample = paragraphs.take(5).join(' ');
    final language = SentenceSplitter.detectLanguage(sample);

    return ParsedBook(
      title: title.isEmpty ? 'Tài liệu chưa đặt tên' : title,
      author: author,
      sourceType: DocumentSourceType.txt,
      sourceRef: sourceRef,
      language: language,
      chapters: [
        ParsedChapter(
          title: 'Nội dung chính',
          paragraphs: paragraphs.isEmpty ? ['(Tài liệu trống)'] : paragraphs,
        ),
      ],
    );
  }
}
