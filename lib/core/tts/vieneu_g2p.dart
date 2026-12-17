import 'dart:convert';

import 'package:flutter/services.dart';

/// Pure-Dart Vietnamese text normalizer and G2P phonemizer matching `sea_g2p`
/// using the 17,646-syllable dictionary bundled in `assets/vi_g2p_dict.json`.
class VieNeuG2p {
  Map<String, String>? _dict;

  Future<void> ensureLoaded() async {
    if (_dict != null) return;
    final raw = await rootBundle.loadString('assets/vi_g2p_dict.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _dict = decoded.map((k, v) => MapEntry(k, v.toString()));
  }

  /// For unit testing without Flutter asset bundle.
  void loadFromMap(Map<String, String> map) {
    _dict = Map<String, String>.from(map);
  }

  String phonemize(String input) {
    final dict = _dict;
    if (dict == null) {
      throw StateError('VieNeuG2p chưa được load dictionary.');
    }

    final normalized = normalizeVietnameseText(input);
    final tokens = RegExp(r"[\p{L}\p{N}]+|[.,!?;:…]", unicode: true)
        .allMatches(normalized)
        .map((m) => m.group(0)!)
        .toList();

    final out = StringBuffer();
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (RegExp(r'^[.,!?;:…]$').hasMatch(token)) {
        out.write(token);
        continue;
      }

      if (out.isNotEmpty) out.write(' ');
      final lower = token.toLowerCase();
      final ipa = dict[lower];
      if (ipa != null) {
        out.write(ipa);
      } else {
        // Fallback: preserve lowercase token characters so OOV handler can skip gracefully
        out.write(lower);
      }
    }

    var result = out.toString().trim();
    if (result.isNotEmpty && !RegExp(r'[.!?…]$').hasMatch(result)) {
      result = '$result.';
    }
    return result;
  }

  /// Normalizes Vietnamese numbers, decimals, and percentages into spoken words.
  static String normalizeVietnameseText(String text) {
    var s = text.replaceAll('\u00A0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    // Percentage: 50% -> 50 phần trăm
    s = s.replaceAllMapped(
      RegExp(r'(\d+(?:[.,]\d+)?)\s*%'),
      (m) => '${m.group(1)} phần trăm',
    );

    // Decimals like 1.5 or 2,5 -> 1 phẩy 5
    s = s.replaceAllMapped(
      RegExp(r'\b(\d+)[.,](\d+)\b'),
      (m) => '${_numberToVi(int.tryParse(m.group(1)!) ?? 0)} phẩy ${_numberToVi(int.tryParse(m.group(2)!) ?? 0)}',
    );

    // Integers up to 999999
    s = s.replaceAllMapped(
      RegExp(r'\b\d{1,6}\b'),
      (m) {
        final n = int.tryParse(m.group(0)!);
        if (n == null) return m.group(0)!;
        return _numberToVi(n);
      },
    );

    return s;
  }

  static const _digits = [
    'không',
    'một',
    'hai',
    'ba',
    'bốn',
    'năm',
    'sáu',
    'bảy',
    'tám',
    'chín',
  ];

  static String _numberToVi(int n) {
    if (n == 0) return 'không';
    if (n < 10) return _digits[n];
    if (n < 20) {
      final unit = n % 10;
      if (unit == 0) return 'mười';
      if (unit == 5) return 'mười lăm';
      return 'mười ${_digits[unit]}';
    }
    if (n < 100) {
      final tens = n ~/ 10;
      final unit = n % 10;
      if (unit == 0) return '${_digits[tens]} mươi';
      if (unit == 1) return '${_digits[tens]} mươi mốt';
      if (unit == 5) return '${_digits[tens]} mươi lăm';
      return '${_digits[tens]} mươi ${_digits[unit]}';
    }
    if (n < 1000) {
      final hundreds = n ~/ 100;
      final rem = n % 100;
      if (rem == 0) return '${_digits[hundreds]} trăm';
      if (rem < 10) return '${_digits[hundreds]} trăm linh ${_digits[rem]}';
      return '${_digits[hundreds]} trăm ${_numberToVi(rem)}';
    }
    final thousands = n ~/ 1000;
    final rem = n % 1000;
    if (rem == 0) return '${_numberToVi(thousands)} nghìn';
    if (rem < 100) {
      return '${_numberToVi(thousands)} nghìn không trăm ${rem < 10 ? 'linh ${_digits[rem]}' : _numberToVi(rem)}';
    }
    return '${_numberToVi(thousands)} nghìn ${_numberToVi(rem)}';
  }
}
