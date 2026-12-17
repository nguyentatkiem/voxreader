import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import '../../../core/models/document_models.dart';
import '../../../core/utils/sentence_splitter.dart';

/// Fetches a web page and extracts the main readable article (Readability-style),
/// stripping navigation bars, scripts, ads, footers, and sidebars.
class WebArticleParser {
  final http.Client _client;

  WebArticleParser({http.Client? client}) : _client = client ?? http.Client();

  Future<ParsedBook> parseUrl(String rawUrl) async {
    final normalizedUrl = _normalizeUrl(rawUrl);
    final uri = Uri.parse(normalizedUrl);

    final response = await _client.get(
      uri,
      headers: const {
        'User-Agent':
            'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Không tải được trang web (HTTP ${response.statusCode})',
      );
    }

    final htmlText = utf8.decode(response.bodyBytes, allowMalformed: true);
    return parseHtml(htmlText: htmlText, url: normalizedUrl);
  }

  ParsedBook parseHtml({
    required String htmlText,
    required String url,
  }) {
    final doc = html_parser.parse(htmlText);
    final uri = Uri.tryParse(url);

    // 1. Extract Title (og:title > h1 > title)
    final ogTitle = doc
        .querySelector('meta[property="og:title"]')
        ?.attributes['content']
        ?.trim();
    final h1Title = doc.querySelector('article h1, main h1, h1')?.text.trim();
    final pageTitle = doc.querySelector('title')?.text.trim();

    final title = [ogTitle, h1Title, pageTitle]
        .firstWhere((t) => t != null && t.isNotEmpty, orElse: () => uri?.host ?? 'Bài viết Web')!;

    // 2. Extract Author / Site name
    final metaAuthor = doc
        .querySelector('meta[name="author"], meta[property="og:site_name"]')
        ?.attributes['content']
        ?.trim();
    final author = (metaAuthor != null && metaAuthor.isNotEmpty)
        ? metaAuthor
        : (uri?.host ?? 'Web');

    // 3. Remove boilerplate & noisy DOM nodes
    const noisySelectors = [
      'script',
      'style',
      'noscript',
      'iframe',
      'svg',
      'nav',
      'header',
      'footer',
      'aside',
      'form',
      'button',
      '.ads',
      '.advertisement',
      '.sidebar',
      '.comments',
      '#comments',
      '.cookie-banner',
      '.related-posts',
      '.share-buttons',
    ];
    for (final selector in noisySelectors) {
      doc.querySelectorAll(selector).forEach((el) => el.remove());
    }

    // 4. Find best main content container by paragraph density scoring
    final bestContainer = _selectMainContainer(doc);
    final paragraphs = _extractParagraphs(bestContainer ?? doc.body);

    if (paragraphs.isEmpty) {
      throw const FormatException('Không trích xuất được nội dung văn bản từ trang web này.');
    }

    final sample = paragraphs.take(5).join(' ');
    final language = SentenceSplitter.detectLanguage(sample);

    return ParsedBook(
      title: title,
      author: author,
      sourceType: DocumentSourceType.web,
      sourceRef: url,
      language: language,
      chapters: [
        ParsedChapter(
          title: title,
          paragraphs: paragraphs,
        ),
      ],
    );
  }

  dom.Element? _selectMainContainer(dom.Document doc) {
    final candidates = doc.querySelectorAll('article, main, [role="main"], section, div');
    dom.Element? best;
    var bestScore = 0.0;

    for (final el in candidates) {
      final pElements = el.querySelectorAll('p');
      if (pElements.isEmpty) continue;

      var textLen = 0;
      for (final p in pElements) {
        final len = p.text.trim().length;
        if (len >= 25) textLen += len;
      }

      if (textLen < 120) continue;

      // Penalize link-heavy containers (menus / news grids)
      final linkTextLen = el
          .querySelectorAll('a')
          .fold<int>(0, (sum, a) => sum + a.text.trim().length);
      final linkDensity = textLen == 0 ? 1.0 : (linkTextLen / textLen).clamp(0.0, 1.0);

      var score = textLen * (1.0 - linkDensity * 0.7);
      final tag = el.localName?.toLowerCase();
      if (tag == 'article') score *= 1.35;
      if (tag == 'main') score *= 1.2;

      if (score > bestScore) {
        bestScore = score;
        best = el;
      }
    }

    return best;
  }

  List<String> _extractParagraphs(dom.Element? root) {
    if (root == null) return const [];
    final results = <String>[];
    final seen = <String>{};

    for (final el in root.querySelectorAll('h1, h2, h3, p, blockquote, li')) {
      final text = el.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.length < 15 && el.localName == 'p') continue;
      if (text.isEmpty || seen.contains(text)) continue;
      seen.add(text);
      results.add(text);
    }

    return results;
  }

  String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }
}

class HttpException implements Exception {
  final String message;
  const HttpException(this.message);

  @override
  String toString() => message;
}
