import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

const _themePrefKey = 'equipped_theme_code';

class ThemeController extends Notifier<AppColors> {
  @override
  AppColors build() {
    Future.microtask(_load);
    return AppColors.darkGold;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_themePrefKey) ?? 'theme_dark_gold';
    state = AppColors.byCode(code);
  }

  Future<void> setThemeCode(String code) async {
    state = AppColors.byCode(code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themePrefKey, code);
  }
}

final appThemeProvider = NotifierProvider<ThemeController, AppColors>(ThemeController.new);
