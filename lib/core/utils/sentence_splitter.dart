/// Splits raw paragraphs into clean, TTS-friendly sentences for Vietnamese and English.
/// Keeps each chunk short enough (~280 chars max) so on-device TTS latency stays low.
class SentenceSplitter {
  static const int maxSentenceLength = 280;

  static final Set<String> _abbreviations = {
    'mr',
    'mrs',
    'ms',
    'dr',
    'prof',
    'sr',
    'jr',
    'vs',
    'etc',
    'e.g',
    'i.e',
    'st',
    'tp',
    'ts',
    'pgs',
    'ths',
    'gs',
    'bs',
    'ks',
    'cn',
    'q',
    'p',
  };

  /// Detects primary language heuristically ('vi' vs 'en').
  static String detectLanguage(String sample) {
    final viDiacritics = RegExp(
      r'[ăâđêôơưĂÂĐÊÔƠƯáàảãạấầẩẫậắằẳẵặéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵ]',
    );
    final matches = viDiacritics.allMatches(sample).length;
    if (sample.isEmpty) return 'vi';
    return (matches / sample.length) > 0.02 ? 'vi' : 'en';
  }

  /// Normalizes whitespace and splits a paragraph into clean sentences.
  static List<String> splitParagraph(String paragraph) {
    final cleaned = paragraph
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('\u00A0', ' ')
        .trim();
    if (cleaned.isEmpty) return const [];

    final rawSentences = <String>[];
    final buffer = StringBuffer();

    for (var i = 0; i < cleaned.length; i++) {
      final char = cleaned[i];
      buffer.write(char);

      final isTerminator =
          char == '.' || char == '!' || char == '?' || char == '…';
      if (!isTerminator) continue;

      // Consume trailing quotes or closing brackets right after punctuation.
      while (i + 1 < cleaned.length &&
          (cleaned[i + 1] == '"' ||
              cleaned[i + 1] == '”' ||
              cleaned[i + 1] == "'" ||
              cleaned[i + 1] == ')' ||
              cleaned[i + 1] == ']')) {
        i++;
        buffer.write(cleaned[i]);
      }

      final atEnd = i + 1 >= cleaned.length;
      final nextIsSpace = !atEnd && cleaned[i + 1] == ' ';

      if (!atEnd && !nextIsSpace) {
        // Likely a decimal number (3.14) or URL (example.com)
        continue;
      }

      final currentText = buffer.toString().trim();
      if (char == '.' && _endsWithAbbreviation(currentText)) {
        continue;
      }

      if (currentText.isNotEmpty) {
        rawSentences.add(currentText);
      }
      buffer.clear();
    }

    final remainder = buffer.toString().trim();
    if (remainder.isNotEmpty) {
      rawSentences.add(remainder);
    }

    // Break overly long sentences at comma/semicolon boundaries for snappy TTS.
    final result = <String>[];
    for (final sentence in rawSentences) {
      if (sentence.length <= maxSentenceLength) {
        result.add(sentence);
      } else {
        result.addAll(_splitLongSentence(sentence));
      }
    }

    return result;
  }

  static bool _endsWithAbbreviation(String text) {
    final match = RegExp(r'([A-Za-zÀ-ỹ.]+)\.$').firstMatch(text);
    if (match == null) return false;
    final token = match.group(1)!.toLowerCase();
    return _abbreviations.contains(token) || token.length == 1;
  }

  static List<String> _splitLongSentence(String sentence) {
    final clauses = sentence.split(RegExp(r'(?<=[,;:])\s+'));
    final chunks = <String>[];
    final current = StringBuffer();

    for (final clause in clauses) {
      if (current.isEmpty) {
        current.write(clause);
      } else if (current.length + 1 + clause.length <= maxSentenceLength) {
        current.write(' ');
        current.write(clause);
      } else {
        chunks.add(current.toString().trim());
        current.clear();
        current.write(clause);
      }
    }

    if (current.isNotEmpty) {
      chunks.add(current.toString().trim());
    }

    return chunks;
  }
}
