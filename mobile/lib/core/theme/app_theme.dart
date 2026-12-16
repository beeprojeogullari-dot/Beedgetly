import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTheme {
  static const double radius = 16;
  static const double minTapTarget = 48;

  /// System fonts that cover ç ğ ı ö ş ü and symbols such as @ if a Google font misses a glyph.
  static const fontFallback = ['Roboto', 'Noto Sans', 'sans-serif'];

  static ThemeData material(AppColors colors) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: colors.backgroundGradient == null ? colors.background : Colors.transparent,
    );

    final inter = GoogleFonts.interTextTheme(base.textTheme);
    TextStyle? weight(TextStyle? style, FontWeight fontWeight) => style?.copyWith(fontWeight: fontWeight);
    final textTheme = inter
        .copyWith(
          displayLarge: weight(inter.displayLarge, FontWeight.w700),
          displayMedium: weight(inter.displayMedium, FontWeight.w700),
          displaySmall: weight(inter.displaySmall, FontWeight.w700),
          headlineLarge: weight(inter.headlineLarge, FontWeight.w700),
          headlineMedium: weight(inter.headlineMedium, FontWeight.w700),
          headlineSmall: weight(inter.headlineSmall, FontWeight.w700),
          titleLarge: weight(inter.titleLarge, FontWeight.w700),
          titleMedium: weight(inter.titleMedium, FontWeight.w700),
          titleSmall: weight(inter.titleSmall, FontWeight.w600),
          bodyLarge: weight(inter.bodyLarge, FontWeight.w500),
          bodyMedium: weight(inter.bodyMedium, FontWeight.w500),
          bodySmall: weight(inter.bodySmall, FontWeight.w500),
          labelLarge: weight(inter.labelLarge, FontWeight.w600),
          labelMedium: weight(inter.labelMedium, FontWeight.w600),
          labelSmall: weight(inter.labelSmall, FontWeight.w600),
        )
        .apply(
          bodyColor: colors.textPrimary,
          displayColor: colors.textPrimary,
          fontFamilyFallback: fontFallback,
        );

    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    OutlineInputBorder outline(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: color),
        );

    return base.copyWith(
      colorScheme: ColorScheme.dark(
        primary: colors.primary,
        onPrimary: colors.onPrimary,
        secondary: colors.primaryDim,
        surface: colors.surface,
        onSurface: colors.textPrimary,
        surfaceContainerHighest: colors.surfaceAlt,
        outline: colors.border,
        error: colors.expense,
      ),
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.backgroundGradient == null ? colors.background : Colors.transparent,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        labelStyle: TextStyle(color: colors.textMuted, fontFamilyFallback: fontFallback),
        hintStyle: TextStyle(color: colors.textMuted, fontFamilyFallback: fontFallback),
        helperStyle: TextStyle(color: colors.textMuted, fontFamilyFallback: fontFallback),
        border: outline(colors.border),
        enabledBorder: outline(colors.border),
        focusedBorder: outline(colors.primary),
        errorBorder: outline(colors.expense),
        focusedErrorBorder: outline(colors.expense),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          minimumSize: const Size.fromHeight(minTapTarget + 4),
          shape: rounded,
          textStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size.fromHeight(minTapTarget + 4),
          side: BorderSide(color: colors.border),
          shape: rounded,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(minTapTarget, minTapTarget),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        shape: const CircleBorder(),
      ),
      bottomAppBarTheme: BottomAppBarThemeData(color: colors.surface),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceAlt,
        contentTextStyle: TextStyle(color: colors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: rounded,
      ),
      dialogTheme: DialogThemeData(backgroundColor: colors.surface, shape: rounded),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.textMuted,
        minTileHeight: minTapTarget + 8,
      ),
      dividerColor: colors.border,
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      extensions: [colors],
    );
  }
}
