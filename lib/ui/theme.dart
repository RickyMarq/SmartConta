import 'package:flutter/material.dart';

class AppTheme {
  static const Color brand   = Color(0xFF0EA5E9);
  static const Color bg      = Color(0xFF0B0F14);
  static const Color surface = Color(0xFF11161C);
  static const Color surface2= Color(0xFF161C23);
  static const Color border  = Color(0xFF1F2A35);
  static const Color textDim = Color(0xFF9FB0C2);

  static ThemeData dark() {
    final base = ThemeData(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: brand,
        brightness: Brightness.dark,
        primary: brand,
        surface: surface,
        surfaceContainer: surface,
        outline: border,
        outlineVariant: border,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontWeight: FontWeight.w600, fontSize: 18, color: Colors.white),
      ),
      dividerTheme: const DividerThemeData(color: border, thickness: 1, space: 1),
      cardColor: surface,
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderSide: const BorderSide(color: border),
          borderRadius: BorderRadius.circular(14),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: border),
          borderRadius: BorderRadius.circular(14),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: brand, width: 1.2),
          borderRadius: BorderRadius.circular(14),
        ),
        hintStyle: const TextStyle(color: textDim),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          padding: WidgetStateProperty.all(
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
          shape: WidgetStateProperty.all(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all(textDim),
          overlayColor: WidgetStateProperty.all(Colors.white.withOpacity(.04)),
        ),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: brand,
        selectionColor: Color(0x400EA5E9),
        selectionHandleColor: brand,
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
