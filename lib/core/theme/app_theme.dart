import 'package:flutter/material.dart';

/// Blue & White editorial theme for VoxReader.
class AppTheme {
  static const Color primaryBlue = Color(0xFF1565C0);
  static const Color brightBlue = Color(0xFF1E88E5);
  static const Color skyBlue = Color(0xFF42A5F5);
  static const Color deepNavy = Color(0xFF0D3B7A);
  static const Color softIceBg = Color(0xFFF4F8FD);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFDCE8F7);
  static const Color activeHighlightBg = Color(0xFFE3F2FD);
  static const Color textPrimary = Color(0xFF0F2544);
  static const Color textSecondary = Color(0xFF5A718F);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0D47A1),
      Color(0xFF1976D2),
      Color(0xFF29B6F6),
    ],
  );

  /// Generates a tasteful blue-spectrum book cover gradient from a book ID.
  static LinearGradient bookCoverGradient(String seed) {
    final hash = seed.codeUnits.fold<int>(0, (a, b) => a + b);
    const palettes = [
      [Color(0xFF0D47A1), Color(0xFF42A5F5)],
      [Color(0xFF1565C0), Color(0xFF26C6DA)],
      [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
      [Color(0xFF0277BD), Color(0xFF4FC3F7)],
      [Color(0xFF006064), Color(0xFF29B6F6)],
      [Color(0xFF283593), Color(0xFF5C6BC0)],
    ];
    final pair = palettes[hash % palettes.length];
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: pair,
    );
  }

  static ThemeData lightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryBlue,
      primary: primaryBlue,
      secondary: brightBlue,
      surface: pureWhite,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: softIceBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: pureWhite,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: pureWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: cardBorder),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: pureWhite,
        selectedColor: primaryBlue,
        side: const BorderSide(color: cardBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: const TextStyle(
          color: textPrimary,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          color: pureWhite,
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: pureWhite,
        indicatorColor: activeHighlightBg,
        elevation: 2,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primaryBlue : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primaryBlue : textSecondary,
          );
        }),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryBlue,
        foregroundColor: pureWhite,
        elevation: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryBlue,
          foregroundColor: pureWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryBlue,
          side: const BorderSide(color: cardBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
