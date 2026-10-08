import 'package:beedget/core/theme/app_colors.dart';
import 'package:beedget/features/home/presentation/home_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every theme has a dark background and keeps income/expense colors', () {
    for (final code in [
      'theme_dark_gold',
      'theme_midnight_blue',
      'theme_emerald',
      'theme_amethyst',
      'theme_copper',
    ]) {
      final colors = AppColors.byCode(code);
      expect(colors.background.computeLuminance(), lessThan(0.05), reason: code);
      expect(colors.income, AppColors.darkGold.income);
      expect(colors.expense, AppColors.darkGold.expense);
    }
  });

  test('unknown theme code falls back to dark gold', () {
    expect(AppColors.byCode('nope'), AppColors.darkGold);
  });

  testWidgets('home shell renders on dark gold background', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
        home: const HomeShell(),
      ),
    );
    expect(find.text('Beedget'), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.darkGold.background);
  });
}
