import 'package:flutter/material.dart';

class CinemaColors {
  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF0D0E12);
  static const Color surfaceElevated = Color(0xFF171920);
  static const Color border = Color(0xFF262936);
  static const Color accent = Color(0xFFE50914);
  static const Color accentSoft = Color(0xFFFF4B55);
  static const Color cyanBadge = Color(0xFF00D2D3);
  static const Color success = Color(0xFF2ECC71);
  static const Color textPrimary = Color(0xFFF5F6FA);
  static const Color textSecondary = Color(0xFFA4A8B8);
  static const Color textMuted = Color(0xFF6B7082);
}

class CinemaTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: CinemaColors.accent,
      secondary: CinemaColors.cyanBadge,
      surface: CinemaColors.surface,
      onPrimary: Colors.white,
      onSecondary: Colors.black,
      onSurface: CinemaColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: CinemaColors.background,
      canvasColor: CinemaColors.surface,
      appBarTheme: const AppBarTheme(
        backgroundColor: CinemaColors.background,
        foregroundColor: CinemaColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xF207080B),
        indicatorColor: CinemaColors.accent.withValues(alpha: 0.2),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? CinemaColors.textPrimary : CinemaColors.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 23,
            color: selected ? CinemaColors.accentSoft : CinemaColors.textMuted,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: CinemaColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: CinemaColors.border, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: CinemaColors.surfaceElevated,
        selectedColor: CinemaColors.accent,
        side: const BorderSide(color: CinemaColors.border),
        labelStyle: const TextStyle(color: CinemaColors.textPrimary, fontSize: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: CinemaColors.surface,
        modalBackgroundColor: CinemaColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: CinemaColors.surfaceElevated,
        contentTextStyle: const TextStyle(color: CinemaColors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
