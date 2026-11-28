import 'package:beedgetly/core/router/app_router.dart';
import 'package:beedgetly/core/theme/app_colors.dart';
import 'package:beedgetly/core/utils/dates.dart';
import 'package:beedgetly/core/utils/money.dart';
import 'package:beedgetly/features/auth/data/session_controller.dart';
import 'package:beedgetly/core/widgets/beedgetly_loader.dart';
import 'package:beedgetly/features/auth/presentation/username_field.dart';
import 'package:beedgetly/features/auth/presentation/welcome_screen.dart';
import 'package:beedgetly/features/profile/data/account_api.dart';
import 'package:beedgetly/features/home/data/daily_series.dart';
import 'package:beedgetly/features/home/presentation/home_shell.dart';
import 'package:beedgetly/features/market/data/market_api.dart';
import 'package:beedgetly/features/market/data/market_models.dart';
import 'package:beedgetly/features/progress/data/progress_api.dart';
import 'package:beedgetly/features/progress/data/progress_models.dart';
import 'package:beedgetly/features/reports/presentation/report_charts.dart';
import 'package:beedgetly/features/reports/presentation/reports_tab.dart';
import 'package:beedgetly/features/reports/data/report_api.dart';
import 'package:beedgetly/features/reports/data/report_models.dart';
import 'package:beedgetly/features/reports/data/report_period.dart';
import 'package:beedgetly/features/transactions/data/transaction_api.dart';
import 'package:beedgetly/features/transactions/data/transaction_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  group('themes', () {
    test('every theme has a dark background and keeps income/expense colors', () {
      for (final code in [
        'theme_dark_gold',
        'theme_midnight_blue',
        'theme_emerald',
        'theme_amethyst',
        'theme_copper',
        'theme_rose',
        'theme_olive',
        'theme_fuchsia',
        'theme_maroon',
        'theme_pine',
        'theme_forest',
        'theme_sea',
        'theme_crimson',
        'theme_ink',
        'theme_wine',
        'theme_sky',
        'theme_lagoon',
      ]) {
        final colors = AppColors.byCode(code);
        expect(colors.background.computeLuminance(), lessThan(0.05), reason: code);
        expect(colors.income, AppColors.darkGold.income);
        expect(colors.expense, AppColors.darkGold.expense);
        if (code.startsWith('theme_') && code != 'theme_midnight_blue' && code != 'theme_emerald' && code != 'theme_amethyst' && code != 'theme_copper') {
          expect(colors.textPrimary, const Color(0xFFFFFFFF), reason: code);
        }
      }
    });

    test('unknown theme code falls back to dark gold', () {
      expect(AppColors.byCode('nope'), AppColors.darkGold);
    });
  });

  group('Money', () {
    test('parses Turkish input', () {
      expect(Money.tryParseTr('45.000')?.kurus, 4500000);
      expect(Money.tryParseTr('45000,5')?.kurus, 4500050);
      expect(Money.tryParseTr('1.234.567,89')?.kurus, 123456789);
      expect(Money.tryParseTr(' 250 ₺')?.kurus, 25000);
      expect(Money.tryParseTr('12,345'), isNull);
      expect(Money.tryParseTr('abc'), isNull);
      expect(Money.tryParseTr('4.50'), isNull);
    });

    test('round-trips the API format without floating point', () {
      expect(Money.fromApi('52000.50').toApi(), '52000.50');
      expect(Money.fromApi('0.1').kurus, 10);
      expect(Money.fromApi('7').toApi(), '7.00');
      expect(Money.fromApi('52000.50').toInput(), '52000,50');
    });
  });

  test('username validation matches backend rules', () {
    expect(validateUsername('ali_42'), isNull);
    expect(validateUsername('Ayse.K'), isNull);
    expect(validateUsername('ab'), isNotNull);
    expect(validateUsername('a' * 21), isNotNull);
    expect(validateUsername('çiğdem'), isNull);
    expect(validateUsername('@Şükrü.Öz'), isNull);
    expect(normalizeUsername('@ışık_İlker'), 'ışık_ilker');
    expect(normalizeUsername('ALI_42'), 'ali_42');
    expect(validateUsername('has space'), isNotNull);
    expect(validateUsername('dash-name'), isNotNull);
  });

  group('router guard', () {
    test('signed-out users only reach login and register', () {
      expect(sessionRedirect(SessionStatus.signedOut, '/'), '/login');
      expect(sessionRedirect(SessionStatus.signedOut, '/register'), isNull);
      expect(sessionRedirect(SessionStatus.signedOut, '/login'), isNull);
    });

    test('profile setup cannot be skipped', () {
      expect(sessionRedirect(SessionStatus.needsProfile, '/'), '/profile-setup');
      expect(sessionRedirect(SessionStatus.needsProfile, '/profile/edit'), '/profile-setup');
      expect(sessionRedirect(SessionStatus.needsProfile, '/profile-setup'), isNull);
    });

    test('ready users leave auth screens for home', () {
      expect(sessionRedirect(SessionStatus.ready, '/login'), '/');
      expect(sessionRedirect(SessionStatus.ready, '/profile-setup'), '/');
      expect(sessionRedirect(SessionStatus.ready, '/profile/edit'), isNull);
      expect(sessionRedirect(SessionStatus.ready, '/history'), isNull);
      expect(sessionRedirect(SessionStatus.ready, '/transactions/new'), isNull);
    });

    test('unfinished registration goes to username claim', () {
      expect(sessionRedirect(SessionStatus.needsUsername, '/'), '/claim-username');
    });

    test('sign-in plays the welcome animation before home', () {
      expect(sessionRedirect(SessionStatus.ready, '/login', pendingWelcome: true), '/welcome');
      expect(sessionRedirect(SessionStatus.ready, '/profile-setup', pendingWelcome: true), '/welcome');
      expect(sessionRedirect(SessionStatus.ready, '/welcome', pendingWelcome: true), isNull);
      expect(sessionRedirect(SessionStatus.ready, '/welcome'), '/');
      expect(sessionRedirect(SessionStatus.needsProfile, '/', pendingWelcome: true), '/profile-setup');
    });
  });

  testWidgets('welcome screen finishes after one animation loop', (tester) async {
    final session = _WelcomeSession();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(session)],
        child: MaterialApp(
          theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
          home: const WelcomeScreen(),
        ),
      ),
    );
    expect(find.byType(BeedgetlyLoader), findsOneWidget);
    await tester.pump(WelcomeScreen.duration - const Duration(milliseconds: 100));
    expect(session.finished, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(session.finished, 1);
    await tester.pumpWidget(const SizedBox());
  });

  test('daily series keeps a bucket for every day in the range', () {
    final start = DateTime(2026, 10, 1);
    final series = buildDailySeries(
      [
        TransactionItem(
          id: '1',
          kind: 'expense',
          amount: Money.fromKurus(150),
          occurredOn: DateTime(2026, 10, 3),
          note: null,
          category: const CategoryItem(
            id: 'c',
            kind: 'expense',
            name: 'Yemek',
            icon: 'restaurant',
            colorHex: '#E5645A',
            isSystem: true,
          ),
        ),
      ],
      start,
      DateTime(2026, 10, 7),
    );
    expect(series, hasLength(7));
    expect(series[2].expense.kurus, 150);
    expect(series[0].income.kurus, 0);
    expect(series.every((day) => day.day.month == 10), isTrue);
  });

  test('report periods match the Monday week and calendar month', () async {
    await initializeDateFormatting('tr');
    final friday = DateTime(2026, 10, 9);
    final week = periodRange(ReportPeriod.week, friday);
    expect(week.start, DateTime(2026, 10, 5));
    expect(week.end, DateTime(2026, 10, 11));
    expect(periodRange(ReportPeriod.month, DateTime(2024, 2, 10)).end, DateTime(2024, 2, 29));
    expect(periodRange(ReportPeriod.year, friday).start, DateTime(2026, 1, 1));
    expect(periodRange(ReportPeriod.year, friday).end, DateTime(2026, 12, 31));
    expect(canGoForward(ReportPeriod.month, DateTime(2026, 9, 1), friday), isTrue);
    expect(canGoForward(ReportPeriod.month, DateTime(2026, 10, 1), friday), isFalse);
    expect(shiftAnchor(ReportPeriod.week, friday, -1), DateTime(2026, 9, 28));
    expect(
      formatPeriodTitle(ReportPeriod.week, week.start, week.end),
      '05.10.2026 – 11.10.2026',
    );
    expect(formatPeriodTitle(ReportPeriod.year, DateTime(2026), DateTime(2026, 12, 31)), '2026');
  });

  testWidgets('report charts draw bars, a tappable donut, and the net line', (tester) async {
    await initializeDateFormatting('tr');
    final series = [
      ReportBucket(
        label: 'Pzt',
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        income: Money.fromKurus(0),
        expense: Money.fromKurus(10000),
      ),
      ReportBucket(
        label: 'Sal',
        start: DateTime(2026, 10, 6),
        end: DateTime(2026, 10, 6),
        income: Money.fromKurus(40000),
        expense: Money.fromKurus(0),
      ),
    ];
    final slices = [
      CategorySlice(
        categoryId: '1',
        name: 'Yemek',
        colorHex: '#E5645A',
        amount: Money.fromKurus(15000),
        share: 0.75,
      ),
      CategorySlice(
        categoryId: '2',
        name: 'Ulaşım',
        colorHex: '#6EA8FE',
        amount: Money.fromKurus(5000),
        share: 0.25,
      ),
    ];
    var selected = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
        home: Scaffold(
          body: ListView(
            children: [
              IncomeExpenseChart(series: series),
              CategoryDonut(
                kind: 'expense',
                slices: slices,
                selected: selected,
                emptyMessage: 'Bu dönemde gider kaydı yok.',
                onSelect: (index) => selected = index,
              ),
              NetLineChart(
                series: series,
                netSeries: [Money.fromKurus(-10000), Money.fromKurus(30000)],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Çubuk'), findsOneWidget);
    expect(find.text('Çizgi'), findsOneWidget);
    expect(find.text('Pzt'), findsWidgets);
    await tester.tap(find.text('Çizgi'));
    await tester.pumpAndSettle();
    expect(find.text('Pzt'), findsWidgets);
    expect(find.text('Yemek'), findsWidgets);
    expect(find.textContaining('150'), findsWidgets);
    await tester.tap(find.text('Ulaşım'));
    expect(selected, 1);
  });

  testWidgets('home shell renders four tabs and the add button', (tester) async {
    final semantics = tester.ensureSemantics();
    await initializeDateFormatting('tr');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transactionApiProvider.overrideWithValue(_EmptyTransactions()),
          reportApiProvider.overrideWithValue(_EmptyReports()),
          inventoryProvider.overrideWith((ref) async => Inventory.empty),
          achievementsProvider.overrideWith((ref) async => AchievementList.empty),
          adviceProvider.overrideWith((ref) async => AdviceList.empty),
        ],
        child: MaterialApp(
          theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    for (final label in ['Raporlar', 'Pazar', 'Profil']) {
      expect(find.byTooltip(label), findsOneWidget);
    }
    expect(find.byTooltip('Ana Sayfa'), findsOneWidget);
    expect(find.byTooltip('İşlem ekle'), findsOneWidget);

    await tester.tap(find.byTooltip('Raporlar'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Haftalık'), findsOneWidget);
    expect(find.text('Aylık'), findsOneWidget);
    expect(find.text('Yıllık'), findsOneWidget);
    expect(find.text('Dolar'), findsOneWidget);
    expect(find.text('Euro'), findsOneWidget);
    expect(find.text('Enflasyon'), findsOneWidget);
    expect(find.text('Faiz'), findsOneWidget);
    expect(find.text('%3,13'), findsOneWidget);
    expect(find.text('%0,42'), findsOneWidget);
    expect(find.text('%0,65'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('Aylık değişim yok'), findsOneWidget);
    await tester.drag(
      find.descendant(of: find.byType(ReportsTab), matching: find.byType(ListView)),
      const Offset(0, -400),
    );
    await tester.pump();
    expect(find.text('Bu dönemde işlem yok.'), findsOneWidget);
    expect(find.text('Tasarruf oranı'), findsOneWidget);
    expect(find.text('Net Bakiye'), findsOneWidget);
    await tester.drag(
      find.descendant(of: find.byType(ReportsTab), matching: find.byType(ListView)),
      const Offset(0, -1500),
    );
    await tester.pump();
    expect(find.text('Haberler'), findsOneWidget);
    expect(find.bySemanticsLabel('5. haber yeri'), findsOneWidget);
    semantics.dispose();
  });
}

class _WelcomeSession extends SessionController {
  _WelcomeSession() : super(auth: null, api: AccountApi(Dio()));

  int finished = 0;

  @override
  void finishWelcome() => finished++;
}

class _EmptyReports extends ReportApi {
  _EmptyReports() : super(Dio());

  @override
  Future<ReportSummary> summary({required ReportPeriod period, required DateTime anchor}) async {
    final range = periodRange(period, anchor);
    return ReportSummary(
      period: period,
      anchor: dateOnly(anchor),
      start: range.start,
      end: range.end,
      income: Money.fromKurus(0),
      expense: Money.fromKurus(0),
      net: Money.fromKurus(0),
      savingsRate: null,
      series: const [],
      netSeries: const [],
      expenseCategories: const [],
      incomeCategories: const [],
    );
  }

  @override
  Future<InvestmentReturns> investments() async {
    return InvestmentReturns(
      items: [
        InvestmentReturn(
          code: 'usd',
          name: 'Dolar',
          change: 12.5,
          startDate: DateTime(2025, 11, 28),
          endDate: DateTime(2026, 11, 28),
        ),
        InvestmentReturn(
          code: 'eur',
          name: 'Euro',
          change: -4.2,
          startDate: DateTime(2025, 11, 21),
          endDate: DateTime(2026, 11, 27),
        ),
      ],
    );
  }

  @override
  Future<MarketSnapshot> indicators() async {
    return MarketSnapshot(
      usd: 41.25,
      eur: 47.8,
      fxDate: DateTime(2026, 10, 24),
      inflationPercent: 2.5,
      inflationMonth: DateTime(2026, 9),
      policyRate: 36,
      rateDate: DateTime(2026, 10, 23),
      usdChange: 3.13,
      eurChange: -0.42,
      inflationChange: 0.65,
    );
  }
}

class _EmptyTransactions extends TransactionApi {
  _EmptyTransactions() : super(Dio());

  @override
  Future<TransactionPage> list({
    DateTime? from,
    DateTime? to,
    String? kind,
    String? categoryId,
    int limit = 20,
    String? cursor,
  }) async {
    return TransactionPage(
      items: const [],
      nextCursor: null,
      income: Money.fromKurus(0),
      expense: Money.fromKurus(0),
    );
  }
}
