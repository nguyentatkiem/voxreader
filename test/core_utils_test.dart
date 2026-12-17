import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:voxreader/core/tts/wav_encoder.dart';
import 'package:voxreader/core/utils/sentence_splitter.dart';
import 'package:voxreader/features/connectors/parsers/txt_parser.dart';
import 'package:voxreader/features/connectors/web_parser/web_article_parser.dart';

void main() {
  group('SentenceSplitter', () {
    test('splits Vietnamese & English sentences while preserving abbreviations', () {
      const text =
          'TS. Nguyễn Văn A đang làm việc tại TP. Hồ Chí Minh. Ông ấy rất thích đọc sách! Bạn có thích không?';
      final sentences = SentenceSplitter.splitParagraph(text);

      expect(sentences.length, 3);
      expect(sentences[0], 'TS. Nguyễn Văn A đang làm việc tại TP. Hồ Chí Minh.');
      expect(sentences[1], 'Ông ấy rất thích đọc sách!');
      expect(sentences[2], 'Bạn có thích không?');
    });

    test('preserves decimal numbers', () {
      const text = 'Tốc độ đọc mặc định là 1.5 lần. Bạn có thể tăng lên 2.0 lần.';
      final sentences = SentenceSplitter.splitParagraph(text);

      expect(sentences.length, 2);
      expect(sentences[0], 'Tốc độ đọc mặc định là 1.5 lần.');
    });

    test('detects Vietnamese vs English accurately', () {
      expect(
        SentenceSplitter.detectLanguage('Ứng dụng đọc sách bằng giọng nói tiếng Việt.'),
        'vi',
      );
      expect(
        SentenceSplitter.detectLanguage('This is an offline neural voice book reader.'),
        'en',
      );
    });
  });

  group('WebArticleParser', () {
    test('extracts main article and strips nav, script, and ads', () {
      const sampleHtml = '''
      <html>
        <head>
          <title>Trang chủ - Báo Mới</title>
          <meta property="og:title" content="Công nghệ TTS offline trên điện thoại" />
          <meta name="author" content="Tech VN" />
        </head>
        <body>
          <nav><a href="/">Trang chủ</a> <a href="/tech">Công nghệ</a></nav>
          <script>console.log("ads");</script>
          <article>
            <h1>Công nghệ TTS offline trên điện thoại</h1>
            <p>Các mô hình giọng nói AI nhỏ gọn như Piper giúp điện thoại đọc sách tự nhiên mà không cần kết nối mạng.</p>
            <p>Người dùng có thể điều chỉnh tốc độ từ 0.5x đến 3.0x một cách mượt mà và tiết kiệm pin.</p>
          </article>
          <footer>Bản quyền 2026</footer>
        </body>
      </html>
      ''';

      final parser = WebArticleParser();
      final book = parser.parseHtml(
        htmlText: sampleHtml,
        url: 'https://example.com/tts-offline',
      );

      expect(book.title, 'Công nghệ TTS offline trên điện thoại');
      expect(book.author, 'Tech VN');
      expect(book.language, 'vi');
      expect(book.chapters.length, 1);
      expect(book.chapters.first.paragraphs.length, greaterThanOrEqualTo(2));
      expect(
        book.chapters.first.paragraphs.join(' '),
        isNot(contains('Bản quyền 2026')),
      );
    });
  });

  group('TxtParser', () {
    test('splits raw text into clean paragraphs', () {
      final parser = TxtParser();
      final book = parser.parseRawText(
        rawText: 'Đoạn thứ nhất.\nTiếp dòng một.\n\nĐoạn thứ hai.',
        title: 'Ghi chú',
        sourceRef: 'local://note.txt',
      );

      expect(book.chapters.first.paragraphs.length, 2);
      expect(book.chapters.first.paragraphs[0], 'Đoạn thứ nhất. Tiếp dòng một.');
      expect(book.chapters.first.paragraphs[1], 'Đoạn thứ hai.');
    });
  });

  group('WavEncoder', () {
    test('creates a valid 44-byte header + PCM16 payload', () {
      final samples = Float32List.fromList([0.0, 0.5, -0.5, 1.0]);
      final bytes = WavEncoder.encodePcm16(samples: samples, sampleRate: 22050);

      expect(bytes.length, 44 + samples.length * 2);
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      expect(String.fromCharCodes(bytes.sublist(36, 40)), 'data');
    });
  });
}
