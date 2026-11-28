import 'package:flutter/material.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.primary,
    required this.primaryDim,
    required this.onPrimary,
    required this.textPrimary,
    required this.textMuted,
    required this.income,
    required this.expense,
    required this.warning,
    required this.link,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color primary;
  final Color primaryDim;
  final Color onPrimary;
  final Color textPrimary;
  final Color textMuted;
  final Color income;
  final Color expense;
  final Color warning;
  final Color link;

  static const darkGold = AppColors(
    background: Color(0xFF191919),
    surface: Color(0xFF242424),
    surfaceAlt: Color(0xFF2E2E2E),
    border: Color(0xFF191919),
    primary: Color(0xFFFFC513),
    primaryDim: Color(0xFFC4900A),
    onPrimary: Color(0xFF191919),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const midnightBlue = AppColors(
    background: Color(0xFF0A0F1E),
    surface: Color(0xFF121A2E),
    surfaceAlt: Color(0xFF1A2540),
    border: Color(0xFF2A3654),
    primary: Color(0xFF6EA8FE),
    primaryDim: Color(0xFF3D7DD6),
    onPrimary: Color(0xFF061018),
    textPrimary: Color(0xFFF6F2E8),
    textMuted: Color(0xFFA8A294),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const emerald = AppColors(
    background: Color(0xFF07110D),
    surface: Color(0xFF0F1C17),
    surfaceAlt: Color(0xFF162821),
    border: Color(0xFF234035),
    primary: Color(0xFF3DDC97),
    primaryDim: Color(0xFF2BAE74),
    onPrimary: Color(0xFF04140C),
    textPrimary: Color(0xFFF6F2E8),
    textMuted: Color(0xFFA8A294),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const amethyst = AppColors(
    background: Color(0xFF0F0A1A),
    surface: Color(0xFF1A1328),
    surfaceAlt: Color(0xFF241A36),
    border: Color(0xFF3A2C52),
    primary: Color(0xFFB388FF),
    primaryDim: Color(0xFF8A5CD6),
    onPrimary: Color(0xFF140A22),
    textPrimary: Color(0xFFF6F2E8),
    textMuted: Color(0xFFA8A294),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const copper = AppColors(
    background: Color(0xFF120A07),
    surface: Color(0xFF1D120D),
    surfaceAlt: Color(0xFF2A1A12),
    border: Color(0xFF3D2A1C),
    primary: Color(0xFFE08A5B),
    primaryDim: Color(0xFFC46A3A),
    onPrimary: Color(0xFF1A0C06),
    textPrimary: Color(0xFFF6F2E8),
    textMuted: Color(0xFFA8A294),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static AppColors byCode(String code) {
    return switch (code) {
      'theme_midnight_blue' => midnightBlue,
      'theme_emerald' => emerald,
      'theme_amethyst' => amethyst,
      'theme_copper' => copper,
      _ => darkGold,
    };
  }

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? primary,
    Color? primaryDim,
    Color? onPrimary,
    Color? textPrimary,
    Color? textMuted,
    Color? income,
    Color? expense,
    Color? warning,
    Color? link,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      primaryDim: primaryDim ?? this.primaryDim,
      onPrimary: onPrimary ?? this.onPrimary,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      warning: warning ?? this.warning,
      link: link ?? this.link,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDim: Color.lerp(primaryDim, other.primaryDim, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      link: Color.lerp(link, other.link, t)!,
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>() ?? AppColors.darkGold;
}
