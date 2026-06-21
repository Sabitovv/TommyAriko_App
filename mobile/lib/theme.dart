import 'package:flutter/material.dart';

class ArikoColors {
  static const primary = Color(0xFF5A0015);
  static const primaryDark = Color(0xFF35000D);
  static const accent = Color(0xFFD4738A);
  static const background = Color(0xFFFBF7F5);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF3F4F6);
  static const text = Color(0xFF1F2937);
  static const muted = Color(0xFF6B7280);
  static const success = Color(0xFF0F9F6E);
  static const warning = Color(0xFFD97706);
  static const error = Color(0xFFDC2626);
  static const info = Color(0xFF3B82F6);
  static const border = Color(0xFFE5E7EB);
  static const inkSoft = Color(0xFF374151);
  static const accentDark = Color(0xFFA83A4F);
  static const deepInk = Color(0xFF160006);
}

class ArikoTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: ArikoColors.primary,
      primary: ArikoColors.primary,
      secondary: ArikoColors.accent,
      surface: ArikoColors.surface,
      error: ArikoColors.error,
    );

    const textTheme = TextTheme(
      displayLarge: TextStyle(fontSize: 34, height: 1.12, fontWeight: FontWeight.w900, color: ArikoColors.text),
      headlineLarge: TextStyle(fontSize: 26, height: 1.16, fontWeight: FontWeight.w900, color: ArikoColors.text),
      headlineMedium: TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w800, color: ArikoColors.text),
      titleLarge: TextStyle(fontSize: 18, height: 1.22, fontWeight: FontWeight.w800, color: ArikoColors.text),
      titleMedium: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w800, color: ArikoColors.text),
      bodyLarge: TextStyle(fontSize: 16, height: 1.42, color: ArikoColors.text),
      bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: ArikoColors.text),
      bodySmall: TextStyle(fontSize: 13, height: 1.35, color: ArikoColors.muted),
      labelLarge: TextStyle(fontSize: 14, height: 1.2, fontWeight: FontWeight.w800),
      labelMedium: TextStyle(fontSize: 12, height: 1.2, fontWeight: FontWeight.w800),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: ArikoColors.background,
      fontFamily: 'Inter',
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: ArikoColors.background,
        foregroundColor: ArikoColors.text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: ArikoColors.text),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        labelStyle: const TextStyle(color: ArikoColors.muted, fontWeight: FontWeight.w700),
        hintStyle: const TextStyle(color: ArikoColors.muted),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: ArikoColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: ArikoColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: ArikoColors.primary, width: 1.7)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: ArikoColors.error)),
        prefixIconColor: ArikoColors.primary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: ArikoColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: ArikoColors.primary,
          side: const BorderSide(color: ArikoColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: Colors.white,
        indicatorColor: ArikoColors.primary.withValues(alpha: .14),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w900 : FontWeight.w700,
            color: states.contains(WidgetState.selected) ? ArikoColors.primary : ArikoColors.muted,
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ArikoColors.primary,
        circularTrackColor: ArikoColors.surfaceAlt,
      ),
    );
  }
}
