import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData get dark => _build(
    brightness: Brightness.dark,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    text: AppColors.darkText,
    muted: AppColors.darkMuted,
    border: Colors.white.withValues(alpha: 0.08),
  );

  static ThemeData get light => _build(
    brightness: Brightness.light,
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    text: AppColors.lightText,
    muted: AppColors.lightMuted,
    border: AppColors.lightBorder,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color text,
    required Color muted,
    required Color border,
  }) {
    final base = ThemeData(
      brightness: brightness,
      useMaterial3: true,
      fontFamily: GoogleFonts.inter().fontFamily,
    );
    final body = GoogleFonts.interTextTheme(base.textTheme)
        .apply(bodyColor: text, displayColor: text);
    final textTheme = body.copyWith(
      displaySmall: GoogleFonts.inter(
        fontSize: AppFontSize.display,
        height: 38 / 30,
        fontWeight: FontWeight.w700,
        color: text,
      ),
      headlineMedium: GoogleFonts.inter(
        fontSize: AppFontSize.large,
        height: 32 / 24,
        fontWeight: FontWeight.w700,
        color: text,
      ),
      headlineSmall: GoogleFonts.inter(
        fontSize: AppFontSize.large,
        height: 28 / 20,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      titleMedium: GoogleFonts.inter(
        fontSize: AppFontSize.title,
        height: 22 / 16,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      bodySmall: GoogleFonts.inter(fontSize: AppFontSize.caption, color: muted),
      labelMedium: GoogleFonts.inter(
        fontSize: AppFontSize.caption,
        fontWeight: FontWeight.w600,
        color: text,
      ),
    );

    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: brightness,
        surface: surface,
        primary: AppColors.primary,
        secondary: AppColors.purple,
        tertiary: AppColors.success,
      ).copyWith(onPrimary: AppColors.onPrimary),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(foregroundColor: AppColors.onPrimary),
      ),
      textTheme: textTheme,
      primaryTextTheme: GoogleFonts.interTextTheme(base.primaryTextTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.dark
            ? const Color(0x995D6A91)
            : AppColors.lightSurface.withValues(alpha: 0.72),
        constraints: const BoxConstraints(minHeight: 48),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
      dividerColor: border,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        backgroundColor: brightness == Brightness.dark
            ? AppColors.darkSurfaceRaised
            : AppColors.lightSurface,
        contentTextStyle: TextStyle(
          color: text,
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: AppColors.primary,
        insetPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.navClearance,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: border),
        ),
      ),
    );
  }
}
