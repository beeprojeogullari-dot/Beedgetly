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
    this.backgroundGradient,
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

  /// Full-screen wash. Null keeps the flat [background].
  final Gradient? backgroundGradient;

  /// Theme tone for outlines. Very dark primaries (ink, maroon) vanish on the background, so take the brighter one.
  Color get accentOutline =>
      primary.computeLuminance() >= primaryDim.computeLuminance() ? primary : primaryDim;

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

  static const rose = AppColors(
    background: Color(0xFF1A1216),
    surface: Color(0xFF24181E),
    surfaceAlt: Color(0xFF2E2028),
    border: Color(0xFF3A2A34),
    primary: Color(0xFFE99AC4),
    primaryDim: Color(0xFFC46B9A),
    onPrimary: Color(0xFF131313),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const olive = AppColors(
    background: Color(0xFF101208),
    surface: Color(0xFF181C10),
    surfaceAlt: Color(0xFF222818),
    border: Color(0xFF2E3822),
    primary: Color(0xFF5C743B),
    primaryDim: Color(0xFF3E5226),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const fuchsia = AppColors(
    background: Color(0xFF1A1014),
    surface: Color(0xFF24161C),
    surfaceAlt: Color(0xFF2E1C24),
    border: Color(0xFF3A2430),
    primary: Color(0xFFFD5B92),
    primaryDim: Color(0xFFD43A72),
    onPrimary: Color(0xFF131313),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const maroon = AppColors(
    background: Color(0xFF140808),
    surface: Color(0xFF1E0E0E),
    surfaceAlt: Color(0xFF281414),
    border: Color(0xFF3A1C1C),
    primary: Color(0xFF800000),
    primaryDim: Color(0xFF5C0000),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const pine = AppColors(
    background: Color(0xFF081412),
    surface: Color(0xFF0E1C18),
    surfaceAlt: Color(0xFF142620),
    border: Color(0xFF1C342C),
    primary: Color(0xFF098765),
    primaryDim: Color(0xFF066553),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const forest = AppColors(
    background: Color(0xFF08140E),
    surface: Color(0xFF0E1C14),
    surfaceAlt: Color(0xFF14261C),
    border: Color(0xFF1C3426),
    primary: Color(0xFF198754),
    primaryDim: Color(0xFF0F6840),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const sea = AppColors(
    background: Color(0xFF081414),
    surface: Color(0xFF0E1C1C),
    surfaceAlt: Color(0xFF142626),
    border: Color(0xFF1C3434),
    primary: Color(0xFF008080),
    primaryDim: Color(0xFF006666),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const crimson = AppColors(
    background: Color(0xFF16080C),
    surface: Color(0xFF200E12),
    surfaceAlt: Color(0xFF2A1418),
    border: Color(0xFF3A1C22),
    primary: Color(0xFFDC143C),
    primaryDim: Color(0xFFA50F2E),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const ink = AppColors(
    background: Color(0xFF05080C),
    surface: Color(0xFF0A1018),
    surfaceAlt: Color(0xFF121A24),
    border: Color(0xFF1B2C3C),
    primary: Color(0xFF0D1B2A),
    primaryDim: Color(0xFF1B3A4B),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const wine = AppColors(
    background: Color(0xFF140A0A),
    surface: Color(0xFF1C1010),
    surfaceAlt: Color(0xFF261616),
    border: Color(0xFF341E1E),
    primary: Color(0xFF772222),
    primaryDim: Color(0xFF551616),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const sky = AppColors(
    background: Color(0xFF081216),
    surface: Color(0xFF0E1A20),
    surfaceAlt: Color(0xFF14242C),
    border: Color(0xFF1C303C),
    primary: Color(0xFF1CBCE8),
    primaryDim: Color(0xFF0E8FB3),
    onPrimary: Color(0xFF131313),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
  );

  static const lagoon = AppColors(
    background: Color(0xFF122033),
    surface: Color(0xFF15283A),
    surfaceAlt: Color(0xFF1C3348),
    border: Color(0xFF2C486A),
    primary: Color(0xFF46BFAB),
    primaryDim: Color(0xFF365F7D),
    onPrimary: Color(0xFF131313),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFB0B0B0),
    income: Color(0xFF5CC8A1),
    expense: Color(0xFFE5645A),
    warning: Color(0xFFF0B429),
    link: Color(0xFF4DA3FF),
    backgroundGradient: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [Color(0xFF2C486A), Color(0xFF365F7D), Color(0xFF46BFAB)],
    ),
  );

  static AppColors byCode(String code) {
    return switch (code) {
      'theme_midnight_blue' => midnightBlue,
      'theme_emerald' => emerald,
      'theme_amethyst' => amethyst,
      'theme_copper' => copper,
      'theme_rose' => rose,
      'theme_olive' => olive,
      'theme_fuchsia' => fuchsia,
      'theme_maroon' => maroon,
      'theme_pine' => pine,
      'theme_forest' => forest,
      'theme_sea' => sea,
      'theme_crimson' => crimson,
      'theme_ink' => ink,
      'theme_wine' => wine,
      'theme_sky' => sky,
      'theme_lagoon' => lagoon,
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
    Gradient? backgroundGradient,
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
      backgroundGradient: backgroundGradient ?? this.backgroundGradient,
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
      backgroundGradient: t < 0.5 ? backgroundGradient : other.backgroundGradient,
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>() ?? AppColors.darkGold;
}
