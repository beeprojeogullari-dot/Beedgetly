import 'dart:async';

import 'package:beedgetly/core/theme/app_colors.dart';
import 'package:beedgetly/core/utils/dates.dart';
import 'package:beedgetly/core/utils/money.dart';
import 'package:beedgetly/features/fixed_expenses/data/fixed_expense_api.dart';
import 'package:beedgetly/features/fixed_expenses/data/fixed_expense_models.dart';
import 'package:beedgetly/features/fixed_expenses/presentation/fixed_expense_calendar_screen.dart';
import 'package:beedgetly/features/habits/data/habit_api.dart';
import 'package:beedgetly/features/habits/data/habit_models.dart';
import 'package:beedgetly/features/habits/presentation/habits_screen.dart';
import 'package:beedgetly/features/home/presentation/home_tab.dart';
import 'package:beedgetly/features/progress/data/progress_api.dart';
import 'package:beedgetly/features/progress/data/progress_models.dart';
import 'package:beedgetly/features/market/data/market_api.dart';
import 'package:beedgetly/features/market/data/market_models.dart';
import 'package:beedgetly/features/market/presentation/market_tab.dart';
import 'package:beedgetly/features/reports/data/report_api.dart';
import 'package:beedgetly/features/reports/data/report_models.dart';
import 'package:beedgetly/features/reports/data/report_period.dart';
import 'package:beedgetly/features/reports/presentation/reports_tab.dart';
import 'package:beedgetly/features/transactions/data/transaction_api.dart';
import 'package:beedgetly/features/transactions/data/transaction_models.dart';
import 'package:beedgetly/features/transactions/presentation/history_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('tr');
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('home hides the previous month until the new month arrives, and a late response cannot overwrite it', (tester) async {
    final api = _GatedTransactions();
    await tester.pumpWidget(
      _app(
        HomeTab(),
        overrides: [
          transactionApiProvider.overrideWithValue(api),
          adviceProvider.overrideWith((ref) async => const AdviceList(disclaimer: '', items: [])),
        ],
      ),
    );
    await tester.pump();
    expect(find.textContaining('111,00'), findsWidgets);
    expect(find.textContaining('222,00'), findsNothing);

    final previous = DateTime(DateTime.now().year, DateTime.now().month - 1);
    api.hold(previous);
    await tester.tap(find.byTooltip('Önceki ay'));
    await tester.pump();
    expect(find.textContaining('111,00'), findsNothing);
    expect(find.bySemanticsLabel('Yükleniyor'), findsOneWidget);

    api.release(previous);
    await tester.pump();
    expect(find.textContaining('222,00'), findsWidgets);
    expect(find.textContaining('111,00'), findsNothing);

    final older = DateTime(previous.year, previous.month - 1);
    api.hold(older);
    await tester.tap(find.byTooltip('Önceki ay'));
    await tester.tap(find.byTooltip('Sonraki ay'));
    await tester.pump();
    api.release(older, amountKurus: 99900);
    await tester.pump();
    expect(find.textContaining('222,00'), findsWidgets);
    expect(find.textContaining('999,00'), findsNothing);
  });

  testWidgets('a late market tab response cannot replace the tab the user is looking at', (tester) async {
    final api = _GatedMarket();
    await tester.pumpWidget(_app(const MarketTab(active: true), overrides: [marketApiProvider.overrideWithValue(api)]));
    await tester.pump();
    expect(find.text('TemaOgesi'), findsOneWidget);

    api.hold('frame');
    await tester.tap(find.text('Çerçeveler'));
    await tester.pump();
    await tester.tap(find.text('Temalar'));
    await tester.pump();
    api.release('theme');
    await tester.pump();
    api.release('frame');
    await tester.pump();
    expect(find.text('TemaOgesi'), findsOneWidget);
    expect(find.text('CerceveOgesi'), findsNothing);
  });

  testWidgets('history does not append the previous filter page after the filter changes', (tester) async {
    final api = _GatedHistory();
    await tester.pumpWidget(_app(const HistoryScreen(), overrides: [transactionApiProvider.overrideWithValue(api)]));
    await tester.pump();
    expect(find.text('MaasKalemi'), findsOneWidget);

    api.holdMore();
    await tester.tap(find.text('Daha fazla'));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(SegmentedButton<String>), matching: find.text('Gider')));
    await tester.pump();
    api.releaseExpense();
    await tester.pump();
    api.releaseMore();
    await tester.pump();
    expect(find.text('YemekKalemi'), findsOneWidget);
    expect(find.text('EskiSayfa'), findsNothing);
    expect(find.text('MaasKalemi'), findsNothing);
  });

  testWidgets('reports hide the previous period totals while the next period loads', (tester) async {
    final api = _GatedReports();
    await tester.pumpWidget(_app(const ReportsTab(active: true), overrides: [reportApiProvider.overrideWithValue(api)]));
    await tester.pump();
    expect(find.textContaining('111,00'), findsWidgets);

    api.hold(DateTime(DateTime.now().year, DateTime.now().month - 1));
    await tester.tap(find.byTooltip('Önceki dönem'));
    await tester.pump();
    expect(find.textContaining('111,00'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    api.release(DateTime(DateTime.now().year, DateTime.now().month - 1));
    await tester.pump();
    expect(find.textContaining('222,00'), findsWidgets);
    expect(find.textContaining('111,00'), findsNothing);
  });

  testWidgets('habits hide the previous period and can load the next page of logs', (tester) async {
    final api = _GatedHabits();
    await tester.pumpWidget(_app(const HabitsScreen(), overrides: [habitApiProvider.overrideWithValue(api)]));
    await tester.pump();
    expect(find.textContaining('111,00'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Daha fazla kayıt'), 200);
    expect(find.text('Daha fazla kayıt'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Haftalık'), -400);
    api.holdWeek();
    await tester.tap(find.text('Haftalık'));
    await tester.pump();
    expect(find.textContaining('111,00'), findsNothing);
    expect(find.bySemanticsLabel('Yükleniyor'), findsOneWidget);

    api.releaseWeek();
    await tester.pump();
    expect(find.textContaining('222,00'), findsWidgets);
    expect(find.textContaining('111,00'), findsNothing);

    await tester.scrollUntilVisible(find.text('Daha fazla kayıt'), 200);
    await tester.tap(find.text('Daha fazla kayıt'));
    await tester.pump();
    expect(find.text('IkinciKayit'), findsOneWidget);
  });

  testWidgets('the calendar shows the opened month names, including after the month changes', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    await tester.pumpWidget(
      _app(
        const FixedExpenseCalendarScreen(),
        overrides: [
          fixedExpenseApiProvider.overrideWithValue(_CalendarExpenses(thisMonth: now.month, previousMonth: previous.month)),
        ],
      ),
    );
    await tester.pump();
    expect(find.text('Takvim'), findsOneWidget);
    expect(find.text('BuAy'), findsWidgets);
    expect(find.text('GecenAy'), findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_left).first);
    await tester.pumpAndSettle();
    expect(find.text('GecenAy'), findsWidgets);
    expect(find.text('BuAy'), findsNothing);
  });
}

Widget _app(Widget home, {required List<Override> overrides}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
      home: home,
    ),
  );
}

TransactionPage _page(int kurus, {String? cursor, List<TransactionItem> items = const []}) {
  return TransactionPage(items: items, nextCursor: cursor, income: Money.fromKurus(kurus), expense: Money.fromKurus(0));
}

class _GatedTransactions extends TransactionApi {
  _GatedTransactions() : super(Dio());

  final Map<String, List<Completer<int>>> _gates = {};
  final Set<Completer<int>> _taken = {};

  String _key(DateTime month) => '${month.year}-${month.month}';

  Completer<int>? _claim(String key) {
    final queue = _gates[key];
    if (queue == null) return null;
    for (final gate in queue) {
      if (_taken.add(gate)) return gate;
    }
    return null;
  }

  int _default(DateTime month) => month.year == DateTime.now().year && month.month == DateTime.now().month ? 11100 : 22200;

  void hold(DateTime month) => _gates.putIfAbsent(_key(month), () => []).add(Completer<int>());

  void release(DateTime month, {int? amountKurus}) {
    final amount = amountKurus ?? _default(month);
    final queue = _gates[_key(month)] ?? const <Completer<int>>[];
    for (final gate in queue) {
      if (!gate.isCompleted) {
        gate.complete(amount);
        return;
      }
    }
  }

  @override
  Future<TransactionPage> list({
    DateTime? from,
    DateTime? to,
    String? kind,
    String? categoryId,
    int limit = 20,
    String? cursor,
  }) async {
    if (from != null && from.day == 1 && to != null && to.month == from.month) {
      final gate = _claim(_key(from));
      final amount = gate == null ? _default(from) : await gate.future;
      return _page(amount);
    }
    return _page(0);
  }
}

class _GatedMarket extends MarketApi {
  _GatedMarket() : super(Dio());

  final Map<String, Completer<void>> _gates = {};

  void hold(String type) => _gates[type] = Completer<void>();

  void release(String type) {
    final gate = _gates[type];
    if (gate == null || gate.isCompleted) {
      _gates[type] = Completer<void>()..complete();
    } else {
      gate.complete();
    }
  }

  @override
  Future<List<MarketItem>> items({String? type}) async {
    final key = type ?? 'theme';
    final gate = _gates[key];
    if (gate != null) await gate.future;
    final name = key == 'frame' ? 'CerceveOgesi' : 'TemaOgesi';
    return [
      MarketItem(
        id: key,
        code: key,
        type: key,
        name: name,
        description: '',
        price: 10,
        assetKey: key,
        owned: true,
        equipped: false,
      ),
    ];
  }
}

CategoryItem _category(String name) {
  return CategoryItem(id: name, kind: 'expense', name: name, icon: 'restaurant', colorHex: '#E5645A', isSystem: true);
}

TransactionItem _tx(String name) {
  return TransactionItem(
    id: name,
    kind: 'expense',
    amount: Money.fromKurus(100),
    occurredOn: DateTime(2026, 12, 1),
    note: null,
    category: _category(name),
  );
}

class _GatedHistory extends TransactionApi {
  _GatedHistory() : super(Dio());

  Completer<void>? _more;
  Completer<void>? _expense;

  void holdMore() => _more = Completer<void>();

  void releaseMore() => _more?.complete();

  void releaseExpense() {
    final gate = _expense;
    if (gate == null || gate.isCompleted) {
      _expense = Completer<void>()..complete();
    } else {
      gate.complete();
    }
  }

  @override
  Future<List<CategoryItem>> categories({String? kind}) async => const [];

  @override
  Future<TransactionPage> list({
    DateTime? from,
    DateTime? to,
    String? kind,
    String? categoryId,
    int limit = 20,
    String? cursor,
  }) async {
    if (cursor != null) {
      _more ??= Completer<void>();
      await _more!.future;
      return _page(0, items: [_tx('EskiSayfa')]);
    }
    if (kind == 'expense') {
      _expense ??= Completer<void>();
      await _expense!.future;
      return _page(0, items: [_tx('YemekKalemi')]);
    }
    return _page(0, cursor: 'c1', items: [_tx('MaasKalemi')]);
  }
}

class _GatedReports extends ReportApi {
  _GatedReports() : super(Dio());

  final Map<String, Completer<int>> _gates = {};

  String _key(DateTime month) => '${month.year}-${month.month}';

  void hold(DateTime month) => _gates[_key(month)] = Completer<int>();

  void release(DateTime month) {
    final key = _key(month);
    final amount = month.month == DateTime.now().month && month.year == DateTime.now().year ? 11100 : 22200;
    final gate = _gates[key];
    if (gate == null || gate.isCompleted) {
      _gates[key] = Completer<int>()..complete(amount);
    } else {
      gate.complete(amount);
    }
  }

  int _default(DateTime month) => month.year == DateTime.now().year && month.month == DateTime.now().month ? 11100 : 22200;

  @override
  Future<ReportSummary> summary({required ReportPeriod period, required DateTime anchor}) async {
    final gate = _gates[_key(anchor)];
    final amount = gate == null ? _default(anchor) : await gate.future;
    final range = periodRange(period, anchor);
    final money = Money.fromKurus(amount);
    return ReportSummary(
      period: period,
      anchor: dateOnly(anchor),
      start: range.start,
      end: range.end,
      income: money,
      expense: Money.fromKurus(0),
      net: money,
      savingsRate: null,
      series: const [],
      netSeries: const [],
      expenseCategories: const [],
      incomeCategories: const [],
    );
  }

  @override
  Future<InvestmentReturns> investments() async => const InvestmentReturns(items: []);

  @override
  Future<MarketSnapshot> indicators() async {
    return MarketSnapshot(
      usd: 1,
      eur: 1,
      fxDate: DateTime(2026, 12, 1),
      inflationPercent: 1,
      inflationMonth: DateTime(2026, 11),
      policyRate: 1,
      rateDate: DateTime(2026, 12, 1),
    );
  }
}

class _GatedHabits extends HabitApi {
  _GatedHabits() : super(Dio());

  Completer<void>? _week;

  void holdWeek() => _week = Completer<void>();

  void releaseWeek() => _week?.complete();

  HabitSummary _summary(HabitChartPeriod period, DateTime anchor, int kurus) {
    final range = period == HabitChartPeriod.week
        ? periodRange(ReportPeriod.week, anchor)
        : periodRange(ReportPeriod.month, anchor);
    final start = period == HabitChartPeriod.day ? dateOnly(anchor) : range.start;
    final end = period == HabitChartPeriod.day ? dateOnly(anchor) : range.end;
    return HabitSummary(
      period: period,
      start: start,
      end: end,
      totalCost: Money.fromKurus(kurus),
      incomeShare: null,
      annualizedCost: Money.fromKurus(kurus),
      series: [
        HabitBucket(label: '1', start: start, cost: Money.fromKurus(kurus), quantity: 1),
      ],
      byType: const [],
    );
  }

  @override
  Future<HabitSummary> summary({required HabitChartPeriod period, required DateTime anchor}) async {
    if (period == HabitChartPeriod.week) {
      _week ??= Completer<void>();
      await _week!.future;
      return _summary(period, anchor, 22200);
    }
    return _summary(period, anchor, 11100);
  }

  @override
  Future<HabitLogPage> logs({DateTime? from, DateTime? to, String? cursor}) async {
    if (cursor != null) {
      return HabitLogPage(items: [_log('IkinciKayit')]);
    }
    return HabitLogPage(items: [_log('IlkKayit')], nextCursor: 'c1');
  }

  HabitLogItem _log(String name) {
    return HabitLogItem(
      id: name,
      occurredOn: DateTime(2026, 12, 1),
      quantity: '1',
      unitCost: Money.fromKurus(100),
      totalCost: Money.fromKurus(100),
      habitType: HabitTypeItem(
        id: name,
        name: name,
        icon: 'local_cafe',
        unitLabel: 'adet',
        defaultUnitCost: Money.fromKurus(100),
        isSystem: true,
      ),
    );
  }
}

class _CalendarExpenses extends FixedExpenseApi {
  _CalendarExpenses({required this.thisMonth, required this.previousMonth}) : super(Dio());

  final int thisMonth;
  final int previousMonth;

  FixedExpenseItem _item(String name, int month) {
    return FixedExpenseItem(
      id: name,
      name: name,
      amount: Money.fromKurus(100),
      kind: 'expense',
      dueDay: 1,
      frequency: 'yearly',
      dueMonth: month,
      dueWeekday: null,
      isActive: true,
      autoRecord: false,
      category: _category(name),
      dueThisMonth: false,
      paid: false,
      dueOn: null,
      attention: null,
      payablePeriod: null,
    );
  }

  @override
  Future<FixedExpenseList> list() async {
    return FixedExpenseList(
      month: '2026-12',
      dueTotal: Money.fromKurus(0),
      incomeShare: null,
      items: [_item('BuAy', thisMonth), _item('GecenAy', previousMonth)],
    );
  }
}
