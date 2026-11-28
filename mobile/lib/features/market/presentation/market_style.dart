import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

IconData marketIcon(String assetKey, {int stage = 2}) {
  return switch (assetKey) {
    'theme_dark_gold' => Icons.dark_mode,
    'theme_midnight_blue' => Icons.nights_stay,
    'theme_emerald' => Icons.park_outlined,
    'theme_amethyst' => Icons.diamond_outlined,
    'theme_copper' => Icons.hardware_outlined,
    'theme_rose' => Icons.local_florist_outlined,
    'theme_olive' => Icons.grass_outlined,
    'theme_fuchsia' => Icons.favorite_outline,
    'theme_maroon' => Icons.wine_bar_outlined,
    'theme_pine' => Icons.forest_outlined,
    'theme_forest' => Icons.park_outlined,
    'theme_sea' => Icons.water_outlined,
    'theme_crimson' => Icons.whatshot_outlined,
    'theme_ink' => Icons.nights_stay_outlined,
    'theme_wine' => Icons.liquor_outlined,
    'theme_sky' => Icons.cloud_outlined,
    'theme_lagoon' => Icons.gradient,
    'frame_gold' || 'frame_silver' || 'frame_emerald' || 'frame_neon' => Icons.circle_outlined,
    'avatar_sun' => Icons.wb_sunny_outlined,
    'avatar_moon' => Icons.nightlight_outlined,
    'avatar_leaf' => Icons.eco_outlined,
    'avatar_wave' => Icons.water,
    'avatar_star' => Icons.star_outline,
    'avatar_fox' => Icons.pets_outlined,
    'badge_spark' => Icons.auto_awesome,
    'badge_compass' => Icons.explore_outlined,
    'badge_shield' => Icons.shield_outlined,
    'badge_crownlet' => Icons.military_tech_outlined,
    'badge_ach_first' => Icons.flag_outlined,
    'badge_ach_ten' => Icons.format_list_numbered,
    'badge_ach_income' => Icons.south_west,
    'badge_ach_fixed' => Icons.event_repeat,
    'badge_ach_habit' => Icons.repeat,
    'badge_ach_streak7' => Icons.local_fire_department_outlined,
    'badge_ach_streak21' => Icons.workspace_premium_outlined,
    'badge_ach_purchase' => Icons.storefront_outlined,
    'badge_ach_milestone' => Icons.route_outlined,
    'badge_ach_active' => Icons.calendar_month_outlined,
    'badge_ach_positive' => Icons.balance_outlined,
    'streak_bolt' => stage <= 0 ? Icons.bolt_outlined : Icons.bolt,
    'streak_crystal' => stage <= 0 ? Icons.diamond_outlined : Icons.diamond,
    'streak_crown' => stage <= 0 ? Icons.workspace_premium_outlined : Icons.workspace_premium,
    'streak_flame' => stage <= 0 ? Icons.local_fire_department_outlined : Icons.local_fire_department,
    _ when assetKey.startsWith('badge_ach') => Icons.emoji_events_outlined,
    _ => Icons.category_outlined,
  };
}

Color frameColor(AppColors colors, String? assetKey) {
  return switch (assetKey) {
    'frame_gold' => colors.primary,
    'frame_silver' => colors.textMuted,
    'frame_emerald' => colors.income,
    'frame_neon' => colors.warning,
    _ => colors.border,
  };
}

class EquippedAvatar extends StatelessWidget {
  const EquippedAvatar({
    super.key,
    required this.avatarKey,
    required this.frameKey,
    this.radius = 44,
  });

  final String? avatarKey;
  final String? frameKey;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return CircleAvatar(
      radius: radius,
      backgroundColor: frameColor(colors, frameKey),
      child: CircleAvatar(
        radius: radius - 4,
        backgroundColor: colors.surfaceAlt,
        child: Icon(
          avatarKey == null ? Icons.person : marketIcon(avatarKey!),
          size: radius,
          color: colors.primary,
        ),
      ),
    );
  }
}
