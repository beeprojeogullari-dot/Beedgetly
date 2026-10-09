import 'package:beedgetly/core/router/app_router.dart';
import 'package:beedgetly/core/theme/app_colors.dart';
import 'package:beedgetly/core/utils/money.dart';
import 'package:beedgetly/features/auth/data/session_controller.dart';
import 'package:beedgetly/features/auth/presentation/username_field.dart';
import 'package:beedgetly/features/home/data/daily_series.dart';
import 'package:beedgetly/features/home/presentation/home_shell.dart';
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
    expect(validateUsername('çiğdem'), isNotNull);
    expect(validateUsername('has space'), isNotNull);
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

  testWidgets('home shell renders four tabs and the add button', (tester) async {
    await initializeDateFormatting('tr');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [transactionApiProvider.overrideWithValue(_EmptyTransactions())],
        child: MaterialApp(
          theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    for (final label in ['Raporlar', 'Pazar', 'Profil']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Ana Sayfa'), findsNWidgets(2));
    expect(find.byTooltip('İşlem ekle'), findsOneWidget);
  });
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
