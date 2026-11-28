import 'package:beedgetly/core/theme/app_colors.dart';
import 'package:beedgetly/features/reports/data/report_models.dart';
import 'package:beedgetly/features/reports/presentation/indicator_cards.dart';
import 'package:beedgetly/features/reports/presentation/investment_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('a real zero monthly change is shown, an unknown one stays a dash', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
        home: Scaffold(
          body: IndicatorBoard(
            snapshot: MarketSnapshot(
              usd: 42,
              eur: 46,
              fxDate: DateTime(2026, 11, 27),
              inflationPercent: 2.5,
              inflationMonth: DateTime(2026, 10, 1),
              policyRate: 38,
              rateDate: DateTime(2026, 11, 27),
              usdChange: 0,
              eurChange: null,
            ),
            loading: false,
            error: null,
            onRetry: () {},
          ),
        ),
      ),
    );

    expect(find.text('27.11.2026'), findsNWidgets(2));
    expect(find.text('Ekim 2026'), findsOneWidget);
    expect(find.text('Kasım 2026'), findsOneWidget);
    expect(find.text('%0,00'), findsOneWidget);
    expect(find.bySemanticsLabel('Aylık değişim yüzde sıfır'), findsOneWidget);
    expect(find.bySemanticsLabel('Aylık değişim yok'), findsNWidgets(3));
  });

  testWidgets('switching the asset changes the percent, and a loss is red', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
        home: Scaffold(
          body: InvestmentSimulation(
            returns: InvestmentReturns(
              items: [
                InvestmentReturn(
                  code: 'usd',
                  name: 'Dolar',
                  change: 12.4,
                  startDate: DateTime(2025, 11, 28),
                  endDate: DateTime(2026, 11, 28),
                ),
                InvestmentReturn(
                  code: 'btc',
                  name: 'Bitcoin',
                  change: -8.5,
                  startDate: DateTime(2025, 11, 21),
                  endDate: DateTime(2026, 11, 27),
                ),
              ],
            ),
            loading: false,
            error: null,
            onRetry: () {},
          ),
        ),
      ),
    );

    expect(find.text('%12,40'), findsOneWidget);
    expect(find.text('28 Kas 2025 → 28 Kas 2026'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);

    await tester.tap(find.text('Bitcoin'));
    await tester.pump();

    expect(find.text('%8,50'), findsOneWidget);
    expect(find.text('%12,40'), findsNothing);
    expect(find.text('21 Kas 2025 → 27 Kas 2026'), findsOneWidget);
    final arrow = tester.widget<Icon>(find.byIcon(Icons.arrow_downward_rounded));
    expect(arrow.color, AppColors.darkGold.expense);
    final percent = tester.widget<Text>(find.text('%8,50'));
    expect(percent.style?.color, AppColors.darkGold.expense);
  });
}
