import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../../../core/models/document_models.dart';
import '../../../core/utils/sentence_splitter.dart';

class EpubParser {
  Future<ParsedBook> parseFile(String filePath) async {
    final bytes = await File(filePath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    // Map lowercase normalized path -> ArchiveFile
    final fileMap = <String, ArchiveFile>{};
    for (final file in archive) {
      if (file.isFile) {
        fileMap[file.name.replaceAll('\\', '/')] = file;
      }
    }

    // 1. Locate OPF path from META-INF/container.xml
    final containerFile = fileMap['META-INF/container.xml'];
    if (containerFile == null) {
      throw const FormatException('Không tìm thấy META-INF/container.xml trong EPUB');
    }

    final containerXml = XmlDocument.parse(
      utf8.decode(containerFile.content as List<int>, allowMalformed: true),
    );
    final rootfileElem = containerXml.findAllElements('rootfile').firstOrNull;
    final opfPath = rootfileElem?.getAttribute('full-path');
    if (opfPath == null || !fileMap.containsKey(opfPath)) {
      throw const FormatException('Không tìm thấy file OPF trong EPUB');
    }

    final opfDir = p.posix.dirname(opfPath);
    final opfXml = XmlDocument.parse(
      utf8.decode(fileMap[opfPath]!.content as List<int>, allowMalformed: true),
    );

    // 2. Extract metadata (title, creator, language)
    final title = _firstTextByLocalName(opfXml, 'title') ??
        p.basenameWithoutExtension(filePath);
    final author = _firstTextByLocalName(opfXml, 'creator') ?? 'Không rõ tác giả';
    final declaredLang = _firstTextByLocalName(opfXml, 'language');

    // 3. Build manifest id -> href map
    final manifest = <String, String>{};
    for (final item in opfXml.findAllElements('item')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id != null && href != null) {
        manifest[id] = Uri.decodeFull(href);
      }
    }

    // 4. Read spine order
    final chapters = <ParsedChapter>[];
    final spineItems = opfXml.findAllElements('itemref');
    var chapterNum = 1;

    for (final itemref in spineItems) {
      final idref = itemref.getAttribute('idref');
      if (idref == null || !manifest.containsKey(idref)) continue;

      final href = manifest[idref]!;
      final resolvedPath = opfDir == '.' ? href : p.posix.normalize(p.posix.join(opfDir, href));
      final chapterFile = fileMap[resolvedPath];
      if (chapterFile == null) continue;

      final rawHtml = utf8.decode(
        chapterFile.content as List<int>,
        allowMalformed: true,
      );
      final doc = html_parser.parse(rawHtml);

      // Remove non-readable elements
      for (final tag in ['script', 'style', 'nav', 'svg']) {
        doc.querySelectorAll(tag).forEach((el) => el.remove());
      }

      final heading = doc.querySelector('h1, h2, h3')?.text.trim();
      final chapterTitle = (heading != null && heading.isNotEmpty)
          ? heading
          : 'Chương $chapterNum';

      final paragraphs = <String>[];
      final blockElements = doc.querySelectorAll('p, h1, h2, h3, h4, li, blockquote');

      if (blockElements.isNotEmpty) {
        for (final el in blockElements) {
          final text = el.text.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (text.isNotEmpty) {
            paragraphs.add(text);
          }
        }
      } else {
        final bodyText = doc.body?.text.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
        if (bodyText.isNotEmpty) {
          paragraphs.add(bodyText);
        }
      }

      if (paragraphs.isNotEmpty) {
        chapters.add(ParsedChapter(title: chapterTitle, paragraphs: paragraphs));
        chapterNum++;
      }
    }

    if (chapters.isEmpty) {
      throw const FormatException('EPUB không có nội dung văn bản đọc được');
    }

    final sample = chapters.first.paragraphs.take(5).join(' ');
    final language = (declaredLang != null && declaredLang.length >= 2)
        ? declaredLang.substring(0, 2).toLowerCase()
        : SentenceSplitter.detectLanguage(sample);

    return ParsedBook(
      title: title,
      author: author,
      sourceType: DocumentSourceType.epub,
      sourceRef: filePath,
      language: language,
      chapters: chapters,
    );
  }

  String? _firstTextByLocalName(XmlDocument doc, String localName) {
    for (final el in doc.descendants.whereType<XmlElement>()) {
      if (el.name.local.toLowerCase() == localName.toLowerCase()) {
        final text = el.innerText.trim();
        if (text.isNotEmpty) return text;
      }
    }
    return null;
  }
}
