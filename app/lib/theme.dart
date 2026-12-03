import 'package:flutter/material.dart';

/// NoteCode 主题 —— Obsidian 风格（色值来自 PRD §6）。
class NoteTheme {
  NoteTheme._();

  /// 深色主题。
  static ThemeData dark() => _build(brightness: Brightness.dark);

  /// 浅色主题。
  static ThemeData light() => _build(brightness: Brightness.light);

  static ThemeData _build({required Brightness brightness}) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: const Color(0xFF8B5CF6),
      onPrimary: Colors.white,
      secondary: const Color(0xFFA78BFA),
      onSecondary: Colors.white,
      error: const Color(0xFFE06C6C),
      onError: Colors.white,
      surface: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFFFFFF),
      onSurface: isDark ? const Color(0xFFDCDCDC) : const Color(0xFF2E2E2E),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFFFFFF),
      // 卡片
      cardTheme: CardThemeData(
        color: isDark ? const Color(0xFF262626) : const Color(0xFFFAFAFA),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isDark ? const Color(0xFF3C3C3C) : const Color(0xFFE2E2E2),
          ),
        ),
      ),
      // AppBar（顶部标题栏）
      appBarTheme: AppBarTheme(
        backgroundColor:
            isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFFFFFF),
        foregroundColor:
            isDark ? const Color(0xFFDCDCDC) : const Color(0xFF2E2E2E),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: isDark ? const Color(0xFFDCDCDC) : const Color(0xFF2E2E2E),
        ),
      ),
      // 底部导航
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor:
            isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFFFFFF),
        selectedItemColor: const Color(0xFF8B5CF6),
        unselectedItemColor:
            isDark ? const Color(0xFF7A7A7A) : const Color(0xFF9A9A9A),
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500),
        unselectedLabelStyle: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500),
      ),
      // 文本
      textTheme: TextTheme(
        bodyMedium: TextStyle(
          fontSize: 15,
          height: 1.75,
          color: isDark ? const Color(0xFFDCDCDC) : const Color(0xFF2E2E2E),
        ),
        titleLarge: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: isDark ? const Color(0xFFDCDCDC) : const Color(0xFF2E2E2E),
        ),
      ),
      // 输入框
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF262626) : const Color(0xFFF4F4F4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: Color(0xFF8B5CF6)),
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      dividerTheme: DividerThemeData(
        color: isDark ? const Color(0xFF3C3C3C) : const Color(0xFFE2E2E2),
        thickness: 1,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Obsidian 深色主题色值（供自定义 widget 使用）。
  static const darkColors = NoteColors(
    bg: Color(0xFF1E1E1E),
    side: Color(0xFF161616),
    elev: Color(0xFF262626),
    hover: Color(0xFF2A2A2A),
    border: Color(0xFF3C3C3C),
    text: Color(0xFFDCDCDC),
    text2: Color(0xFFA6A6A6),
    text3: Color(0xFF7A7A7A),
    accent: Color(0xFF8B5CF6),
    accent2: Color(0xFFA78BFA),
    warn: Color(0xFFE0A82E),
    good: Color(0xFF4CAF7D),
    bad: Color(0xFFE06C6C),
  );

  /// Obsidian 浅色主题色值。
  static const lightColors = NoteColors(
    bg: Color(0xFFFFFFFF),
    side: Color(0xFFF6F6F6),
    elev: Color(0xFFFAFAFA),
    hover: Color(0xFFF0F0F0),
    border: Color(0xFFE2E2E2),
    text: Color(0xFF2E2E2E),
    text2: Color(0xFF6B6B6B),
    text3: Color(0xFF9A9A9A),
    accent: Color(0xFF7C3AEE),
    accent2: Color(0xFF6D28D9),
    warn: Color(0xFFE0A82E),
    good: Color(0xFF4CAF7D),
    bad: Color(0xFFE06C6C),
  );
}

/// 一组主题色值（对应 PRD §6 色表）。
class NoteColors {
  const NoteColors({
    required this.bg,
    required this.side,
    required this.elev,
    required this.hover,
    required this.border,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.accent2,
    required this.warn,
    required this.good,
    required this.bad,
  });

  final Color bg;
  final Color side;
  final Color elev;
  final Color hover;
  final Color border;
  final Color text;
  final Color text2;
  final Color text3;
  final Color accent;
  final Color accent2;
  final Color warn;
  final Color good;
  final Color bad;
}
