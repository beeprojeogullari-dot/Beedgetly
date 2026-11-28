import 'package:beedgetly/core/theme/app_colors.dart';
import 'package:beedgetly/features/transactions/presentation/recurrence_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('salary starts recurring and weekdays use Turkish names', (tester) async {
    await tester.pumpWidget(_app(RecurrenceSection(
      kind: 'income',
      categoryName: 'Maaş',
      categoryIsSystem: true,
      date: DateTime(2026, 11, 2),
    )));

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('Pazartesi'), findsNothing);

    await tester.tap(find.text('Haftalık'));
    await tester.pumpAndSettle();
    for (final name in const ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar']) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('other categories start with the switch off', (tester) async {
    await tester.pumpWidget(_app(RecurrenceSection(
      kind: 'expense',
      categoryName: 'Yemek',
      categoryIsSystem: true,
      date: DateTime(2026, 11, 2),
    )));

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.text('Pazartesi'), findsNothing);
  });
}

Widget _app(Widget child) {
  return MaterialApp(
    theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
    home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)),
  );
}
