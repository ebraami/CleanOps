import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract class AdminColors {
  static const Color navy = Color(0xFF0B1F3B);
  static const Color navySoft = Color(0xFF152D4F);
  static const Color navyHover = Color(0xFF1A365D);
  static const Color orange = Color(0xFFF58220);
  static const Color orangeHover = Color(0xFFE07112);
  static const Color orangeSoft = Color(0xFFFFF4E8);
  static const Color canvas = Color(0xFFFAF8F5);
  static const Color card = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE3E7EE);
  static const Color divider = Color(0xFFEDF0F5);
  static const Color textPrimary = Color(0xFF0B1F3B);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color railText = Color(0xFFD6DEEA);
  static const Color railMuted = Color(0xFF8EA1BC);

  static const Color error = Color(0xFFE5484D);
  static const Color errorFill = Color(0xFFFDECEC);
  static const Color errorText = Color(0xFF8A1F17);

  static const Color success = Color(0xFF2E9B3E);
  static const Color successFill = Color(0xFFE8F5EA);
  static const Color successText = Color(0xFF1E6B2B);

  static const Color amberFill = Color(0xFFFFF4E0);
  static const Color amberStroke = Color(0xFFF5A623);
  static const Color amberText = Color(0xFF7A4A00);

  static const Color infoFill = Color(0xFFE8F1FD);
  static const Color infoStroke = Color(0xFF3B82F6);
  static const Color infoText = Color(0xFF1E40AF);

  static const Color neutralFill = Color(0xFFF1F4F8);
  static const Color neutralText = Color(0xFF475569);

  static const double railWidth = 240;
}

class AdminTheme {
  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AdminColors.navy,
        primary: AdminColors.navy,
        secondary: AdminColors.orange,
        surface: AdminColors.card,
        error: AdminColors.error,
      ),
      scaffoldBackgroundColor: AdminColors.canvas,
      dividerColor: AdminColors.border,
    );

    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
      bodyColor: AdminColors.textPrimary,
      displayColor: AdminColors.textPrimary,
    );

    return base.copyWith(
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: AdminColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AdminColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AdminColors.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AdminColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AdminColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AdminColors.navy, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AdminColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AdminColors.error, width: 1.5),
        ),
        labelStyle: const TextStyle(color: AdminColors.textSecondary),
        hintStyle: const TextStyle(color: AdminColors.textMuted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AdminColors.orange,
          foregroundColor: AdminColors.navy,
          disabledBackgroundColor: const Color(0xFFE9ECEF),
          disabledForegroundColor: AdminColors.textMuted,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AdminColors.navy,
          side: const BorderSide(color: AdminColors.border),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AdminColors.navy,
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AdminColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AdminColors.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AdminColors.navy,
        contentTextStyle: GoogleFonts.plusJakartaSans(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
