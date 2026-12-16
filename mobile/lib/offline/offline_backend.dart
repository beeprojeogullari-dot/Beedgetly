import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../core/utils/dates.dart';
import '../core/utils/money.dart';
import '../features/fixed_expenses/data/fixed_expense_api.dart';
import '../features/fixed_expenses/data/fixed_expense_models.dart';
import '../features/fixed_expenses/domain/occurrences.dart';
import '../features/habits/data/habit_api.dart';
import '../features/habits/data/habit_models.dart';
import '../features/market/data/market_api.dart';
import '../features/market/data/market_models.dart';
import '../features/profile/data/account_api.dart';
import '../features/profile/data/profile_models.dart';
import '../features/progress/data/progress_api.dart';
import '../features/progress/data/progress_models.dart';
import '../features/reports/data/report_api.dart';
import '../features/reports/data/report_models.dart';
import '../features/reports/data/report_period.dart';
import '../features/streak/data/streak_api.dart';
import '../features/streak/data/streak_models.dart';
import '../features/transactions/data/transaction_api.dart';
import '../features/transactions/data/transaction_models.dart';

class OfflineStore {
  OfflineStore._();

  static final instance = OfflineStore._();

  static const _key = 'beedgetly_offline_v1';

  SharedPreferences? _prefs;
  var coins = 250;
  var username = 'deneme';
  var email = 'offline@beedgetly.app';
  var profileCompleted = true;
  UserProfile profile = UserProfile(
    monthlyIncome: Money.fromKurus(2000000),
    occupation: 'Deneme',
    gender: Gender.female,
    education: Education.bachelor,
    age: 30,
    city: 'Ankara',
  );
  final categories = <CategoryItem>[];
  final transactions = <_Tx>[];
  final fixed = <_Fixed>[];
  final habitTypes = <HabitTypeItem>[];
  final habitLogs = <_HabitLog>[];
  final checkins = <String>{};
  final owned = <String>{};
  final equipped = <String, String>{};
  final unlockedAchievements = <String>{};
  final unlockedMilestones = <String>{};

  Me get me => Me(
        id: 'offline',
        username: username,
        email: email,
        profileCompleted: profileCompleted,
        coins: coins,
      );

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw == null) {
      _seed();
      await persist();
      return;
    }
    final json = jsonDecode(raw) as Map<String, dynamic>;
    coins = json['coins'] as int? ?? 250;
    username = json['username'] as String? ?? 'deneme';
    email = json['email'] as String? ?? 'offline@beedgetly.app';
    profileCompleted = json['profile_completed'] as bool? ?? true;
    final profileJson = json['profile'];
    if (profileJson is Map) {
      profile = UserProfile.fromJson(Map<String, dynamic>.from(profileJson));
    }
    categories
      ..clear()
      ..addAll([
        for (final row in json['categories'] as List? ?? const [])
          CategoryItem.fromJson(Map<String, dynamic>.from(row as Map)),
      ]);
    transactions
      ..clear()
      ..addAll([
        for (final row in json['transactions'] as List? ?? const []) _Tx.fromJson(Map<String, dynamic>.from(row as Map)),
      ]);
    fixed
      ..clear()
      ..addAll([
        for (final row in json['fixed'] as List? ?? const []) _Fixed.fromJson(Map<String, dynamic>.from(row as Map)),
      ]);
    habitTypes
      ..clear()
      ..addAll([
        for (final row in json['habit_types'] as List? ?? const [])
          HabitTypeItem.fromJson(Map<String, dynamic>.from(row as Map)),
      ]);
    habitLogs
      ..clear()
      ..addAll([
        for (final row in json['habit_logs'] as List? ?? const [])
          _HabitLog.fromJson(Map<String, dynamic>.from(row as Map)),
      ]);
    checkins
      ..clear()
      ..addAll([for (final day in json['checkins'] as List? ?? const []) day as String]);
    owned
      ..clear()
      ..addAll([for (final id in json['owned'] as List? ?? const []) id as String]);
    equipped
      ..clear()
      ..addAll({
        for (final entry in (json['equipped'] as Map? ?? const {}).entries)
          entry.key as String: entry.value as String,
      });
    unlockedAchievements
      ..clear()
      ..addAll([for (final id in json['achievements'] as List? ?? const []) id as String]);
    unlockedMilestones
      ..clear()
      ..addAll([for (final id in json['milestones'] as List? ?? const []) id as String]);
  }

  Future<void> persist() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(_key, jsonEncode(_toJson()));
  }

  Future<void> reset() async {
    categories.clear();
    transactions.clear();
    fixed.clear();
    habitTypes.clear();
    habitLogs.clear();
    checkins.clear();
    owned.clear();
    equipped.clear();
    unlockedAchievements.clear();
    unlockedMilestones.clear();
    _seed();
    await persist();
  }

  void _seed() {
    coins = 250;
    username = 'deneme';
    email = 'offline@beedgetly.app';
    profileCompleted = true;
    profile = UserProfile(
      monthlyIncome: Money.fromKurus(2000000),
      occupation: 'Deneme',
      gender: Gender.female,
      education: Education.bachelor,
      age: 30,
      city: 'Ankara',
    );
    categories.addAll(const [
      CategoryItem(id: 'income-salary', kind: 'income', name: 'Maaş', icon: 'work', colorHex: '#3DDC97', isSystem: true),
      CategoryItem(id: 'expense-market', kind: 'expense', name: 'Market', icon: 'shopping_cart', colorHex: '#E5645A', isSystem: true),
      CategoryItem(id: 'expense-transport', kind: 'expense', name: 'Ulaşım', icon: 'directions_bus', colorHex: '#5B8DEF', isSystem: true),
      CategoryItem(id: 'expense-bills', kind: 'expense', name: 'Faturalar', icon: 'receipt_long', colorHex: '#E6A23C', isSystem: true),
      CategoryItem(id: 'expense-fun', kind: 'expense', name: 'Eğlence', icon: 'movie', colorHex: '#C084FC', isSystem: true),
    ]);
    final today = dateOnly(DateTime.now());
    transactions.addAll([
      _Tx('tx-salary', 'income', 'income-salary', 2000000, DateTime(today.year, today.month, 1), 'Örnek maaş'),
      _Tx('tx-market', 'expense', 'expense-market', 45000, DateTime(today.year, today.month, 3), 'Örnek market'),
      _Tx('tx-bus', 'expense', 'expense-transport', 18000, DateTime(today.year, today.month, 4), 'Örnek ulaşım'),
    ]);
    fixed.add(
      _Fixed(
        id: 'fix-spotify',
        name: 'Spotify',
        amount: Money.fromKurus(5500),
        kind: 'expense',
        dueDay: 1,
        dueWeekday: null,
        frequency: 'monthly',
        dueMonth: null,
        isActive: true,
        autoRecord: false,
        categoryId: 'expense-fun',
      ),
    );
    habitTypes.add(
      HabitTypeItem(
        id: 'habit-coffee',
        name: 'Kahve',
        icon: 'local_cafe',
        unitLabel: 'adet',
        defaultUnitCost: Money.fromKurus(9000),
        isSystem: true,
      ),
    );
    owned.add('streak-flame');
    equipped['streak_icon'] = 'streak-flame';
  }

  Map<String, dynamic> _toJson() => {
        'coins': coins,
        'username': username,
        'email': email,
        'profile_completed': profileCompleted,
        'profile': profile.toJson(),
        'categories': [
          for (final item in categories)
            {
              'id': item.id,
              'kind': item.kind,
              'name': item.name,
              'icon': item.icon,
              'color': item.colorHex,
              'is_system': item.isSystem,
            },
        ],
        'transactions': [for (final item in transactions) item.toJson()],
        'fixed': [for (final item in fixed) item.toJson()],
        'habit_types': [
          for (final item in habitTypes)
            {
              'id': item.id,
              'name': item.name,
              'icon': item.icon,
              'unit_label': item.unitLabel,
              'default_unit_cost': item.defaultUnitCost?.toApi(),
              'is_system': item.isSystem,
            },
        ],
        'habit_logs': [for (final item in habitLogs) item.toJson()],
        'checkins': checkins.toList(),
        'owned': owned.toList(),
        'equipped': equipped,
        'achievements': unlockedAchievements.toList(),
        'milestones': unlockedMilestones.toList(),
      };

  CategoryItem category(String id) => categories.firstWhere((item) => item.id == id);

  String nextId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}';
}

class _Tx {
  _Tx(this.id, this.kind, this.categoryId, this.kurus, this.occurredOn, this.note);

  final String id;
  final String kind;
  final String categoryId;
  int kurus;
  DateTime occurredOn;
  String? note;

  TransactionItem toItem(OfflineStore store) => TransactionItem(
        id: id,
        kind: kind,
        amount: Money.fromKurus(kurus),
        occurredOn: occurredOn,
        note: note,
        category: store.category(categoryId),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'category_id': categoryId,
        'kurus': kurus,
        'occurred_on': formatIsoDate(occurredOn),
        'note': note,
      };

  factory _Tx.fromJson(Map<String, dynamic> json) => _Tx(
        json['id'] as String,
        json['kind'] as String,
        json['category_id'] as String,
        json['kurus'] as int,
        parseIsoDate(json['occurred_on'] as String),
        json['note'] as String?,
      );
}

class _Fixed {
  _Fixed({
    required this.id,
    required this.name,
    required this.amount,
    required this.kind,
    required this.dueDay,
    required this.dueWeekday,
    required this.frequency,
    required this.dueMonth,
    required this.isActive,
    required this.autoRecord,
    required this.categoryId,
    Set<String>? paid,
  }) : paid = paid ?? {};

  final String id;
  String name;
  Money amount;
  String kind;
  int? dueDay;
  int? dueWeekday;
  String frequency;
  int? dueMonth;
  bool isActive;
  bool autoRecord;
  String categoryId;
  final Set<String> paid;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kurus': amount.kurus,
        'kind': kind,
        'due_day': dueDay,
        'due_weekday': dueWeekday,
        'frequency': frequency,
        'due_month': dueMonth,
        'is_active': isActive,
        'auto_record': autoRecord,
        'category_id': categoryId,
        'paid': paid.toList(),
      };

  factory _Fixed.fromJson(Map<String, dynamic> json) => _Fixed(
        id: json['id'] as String,
        name: json['name'] as String,
        amount: Money.fromKurus(json['kurus'] as int),
        kind: json['kind'] as String,
        dueDay: json['due_day'] as int?,
        dueWeekday: json['due_weekday'] as int?,
        frequency: json['frequency'] as String,
        dueMonth: json['due_month'] as int?,
        isActive: json['is_active'] as bool,
        autoRecord: json['auto_record'] as bool,
        categoryId: json['category_id'] as String,
        paid: {for (final period in json['paid'] as List? ?? const []) period as String},
      );
}

class _HabitLog {
  _HabitLog(this.id, this.typeId, this.occurredOn, this.quantity, this.unitKurus);

  final String id;
  final String typeId;
  DateTime occurredOn;
  String quantity;
  int unitKurus;

  int get totalKurus {
    final count = double.tryParse(quantity.replaceAll(',', '.')) ?? 0;
    return (unitKurus * count).round();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type_id': typeId,
        'occurred_on': formatIsoDate(occurredOn),
        'quantity': quantity,
        'unit_kurus': unitKurus,
      };

  factory _HabitLog.fromJson(Map<String, dynamic> json) => _HabitLog(
        json['id'] as String,
        json['type_id'] as String,
        parseIsoDate(json['occurred_on'] as String),
        json['quantity'] as String,
        json['unit_kurus'] as int,
      );
}

class OfflineAccountApi extends AccountApi {
  OfflineAccountApi(this.store) : super(Dio());

  final OfflineStore store;

  @override
  Future<UsernameAvailability> usernameAvailable(String username) async {
    final trimmed = username.trim();
    final valid = RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(trimmed);
    return UsernameAvailability(valid: valid, available: valid);
  }

  @override
  Future<Me> register(String username, {required bool commercialMessages}) async {
    store.username = username.trim();
    store.profileCompleted = false;
    await store.persist();
    return store.me;
  }

  @override
  Future<Me> me() async => store.me;

  @override
  Future<void> deleteMe() => store.reset();

  @override
  Future<UserProfile> profile() async => store.profile;

  @override
  Future<UserProfile> saveProfile(UserProfile profile) async {
    store.profile = profile;
    store.profileCompleted = true;
    await store.persist();
    return profile;
  }
}

class OfflineTransactionApi extends TransactionApi {
  OfflineTransactionApi(this.store) : super(Dio());

  final OfflineStore store;

  @override
  Future<List<CategoryItem>> categories({String? kind}) async {
    return [for (final item in store.categories) if (kind == null || item.kind == kind) item];
  }

  @override
  Future<CategoryItem> createCategory({
    required String kind,
    required String name,
    required String icon,
    required String color,
  }) async {
    final item = CategoryItem(
      id: store.nextId('cat'),
      kind: kind,
      name: name,
      icon: icon,
      colorHex: color,
      isSystem: false,
    );
    store.categories.add(item);
    await store.persist();
    return item;
  }

  @override
  Future<CategoryItem> updateCategory({
    required String id,
    required String name,
    required String icon,
    required String color,
  }) async {
    final index = store.categories.indexWhere((item) => item.id == id);
    final current = store.categories[index];
    final next = CategoryItem(
      id: current.id,
      kind: current.kind,
      name: name,
      icon: icon,
      colorHex: color,
      isSystem: current.isSystem,
    );
    store.categories[index] = next;
    await store.persist();
    return next;
  }

  @override
  Future<void> deleteCategory(String id) async {
    store.categories.removeWhere((item) => item.id == id && !item.isSystem);
    await store.persist();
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
    final matched = [
      for (final item in store.transactions)
        if ((from == null || !dateOnly(item.occurredOn).isBefore(dateOnly(from))) &&
            (to == null || !dateOnly(item.occurredOn).isAfter(dateOnly(to))) &&
            (kind == null || item.kind == kind) &&
            (categoryId == null || item.categoryId == categoryId))
          item,
    ]..sort((a, b) => b.occurredOn.compareTo(a.occurredOn));
    final start = int.tryParse(cursor ?? '') ?? 0;
    final page = matched.skip(start).take(limit).toList();
    final next = start + page.length < matched.length ? '${start + page.length}' : null;
    var income = 0;
    var expense = 0;
    for (final item in matched) {
      if (item.kind == 'income') {
        income += item.kurus;
      } else {
        expense += item.kurus;
      }
    }
    return TransactionPage(
      items: [for (final item in page) item.toItem(store)],
      nextCursor: next,
      income: Money.fromKurus(income),
      expense: Money.fromKurus(expense),
    );
  }

  @override
  Future<TransactionItem> save({
    String? id,
    required String kind,
    required String categoryId,
    required Money amount,
    required DateTime occurredOn,
    String? note,
    Map<String, dynamic>? recurrence,
  }) async {
    final day = dateOnly(occurredOn);
    final _Tx row;
    if (id == null) {
      row = _Tx(store.nextId('tx'), kind, categoryId, amount.kurus, day, note);
      store.transactions.add(row);
      if (recurrence != null) {
        store.fixed.add(
          _Fixed(
            id: store.nextId('fix'),
            name: store.category(categoryId).name,
            amount: amount,
            kind: kind,
            dueDay: recurrence['due_day'] as int?,
            dueWeekday: recurrence['due_weekday'] as int?,
            frequency: recurrence['frequency'] as String? ?? 'monthly',
            dueMonth: recurrence['due_month'] as int?,
            isActive: true,
            autoRecord: true,
            categoryId: categoryId,
          ),
        );
      }
    } else {
      row = store.transactions.firstWhere((item) => item.id == id);
      final index = store.transactions.indexOf(row);
      final next = _Tx(row.id, kind, categoryId, amount.kurus, day, note);
      store.transactions[index] = next;
      await store.persist();
      return next.toItem(store);
    }
    await store.persist();
    return row.toItem(store);
  }

  @override
  Future<void> deleteTransaction(String id) async {
    store.transactions.removeWhere((item) => item.id == id);
    await store.persist();
  }
}

class OfflineReportApi extends ReportApi {
  OfflineReportApi(this.store) : super(Dio());

  final OfflineStore store;

  @override
  Future<ReportSummary> summary({required ReportPeriod period, required DateTime anchor}) async {
    final range = periodRange(period, anchor);
    final rows = [
      for (final item in store.transactions)
        if (!dateOnly(item.occurredOn).isBefore(range.start) && !dateOnly(item.occurredOn).isAfter(range.end)) item,
    ];
    final buckets = _buckets(period, range);
    for (final row in rows) {
      final day = dateOnly(row.occurredOn);
      final bucket = buckets.firstWhere(
        (item) => !day.isBefore(item.start) && !day.isAfter(item.end),
        orElse: () => buckets.last,
      );
      final index = buckets.indexOf(bucket);
      final income = row.kind == 'income' ? bucket.income.kurus + row.kurus : bucket.income.kurus;
      final expense = row.kind == 'expense' ? bucket.expense.kurus + row.kurus : bucket.expense.kurus;
      buckets[index] = ReportBucket(
        label: bucket.label,
        start: bucket.start,
        end: bucket.end,
        income: Money.fromKurus(income),
        expense: Money.fromKurus(expense),
      );
    }
    var income = 0;
    var expense = 0;
    for (final row in rows) {
      if (row.kind == 'income') {
        income += row.kurus;
      } else {
        expense += row.kurus;
      }
    }
    return ReportSummary(
      period: period,
      anchor: dateOnly(anchor),
      start: range.start,
      end: range.end,
      income: Money.fromKurus(income),
      expense: Money.fromKurus(expense),
      net: Money.fromKurus(income - expense),
      savingsRate: income == 0 ? null : (income - expense) / income,
      series: buckets,
      netSeries: [for (final bucket in buckets) bucket.income - bucket.expense],
      expenseCategories: _slices(rows, 'expense'),
      incomeCategories: _slices(rows, 'income'),
    );
  }

  List<CategorySlice> _slices(List<_Tx> rows, String kind) {
    final totals = <String, int>{};
    for (final row in rows) {
      if (row.kind != kind) continue;
      totals[row.categoryId] = (totals[row.categoryId] ?? 0) + row.kurus;
    }
    final sum = totals.values.fold<int>(0, (a, b) => a + b);
    return [
      for (final entry in totals.entries)
        CategorySlice(
          categoryId: entry.key,
          name: store.category(entry.key).name,
          colorHex: store.category(entry.key).colorHex,
          amount: Money.fromKurus(entry.value),
          share: sum == 0 ? 0 : entry.value / sum,
        ),
    ];
  }

  List<ReportBucket> _buckets(ReportPeriod period, PeriodRange range) {
    if (period == ReportPeriod.year) {
      return [
        for (var month = 1; month <= 12; month++)
          ReportBucket(
            label: turkishMonths[month - 1].substring(0, 3),
            start: DateTime(range.start.year, month),
            end: DateTime(range.start.year, month + 1, 0),
            income: Money.fromKurus(0),
            expense: Money.fromKurus(0),
          ),
      ];
    }
    if (period == ReportPeriod.week) {
      return [
        for (var i = 0; i < 7; i++)
          ReportBucket(
            label: '${range.start.add(Duration(days: i)).day}',
            start: range.start.add(Duration(days: i)),
            end: range.start.add(Duration(days: i)),
            income: Money.fromKurus(0),
            expense: Money.fromKurus(0),
          ),
      ];
    }
    final end = range.end;
    return [
      for (var day = range.start; !day.isAfter(end); day = day.add(const Duration(days: 1)))
        ReportBucket(
          label: '${day.day}',
          start: day,
          end: day,
          income: Money.fromKurus(0),
          expense: Money.fromKurus(0),
        ),
    ];
  }

  @override
  Future<MarketSnapshot> indicators() async {
    final today = dateOnly(DateTime.now());
    return MarketSnapshot(
      usd: 38.5,
      eur: 41.2,
      fxDate: today,
      inflationPercent: 32,
      inflationMonth: DateTime(today.year, today.month - 1),
      policyRate: 40,
      rateDate: today,
      usdChange: 0.2,
      eurChange: 0.1,
      inflationChange: -0.4,
      rateChange: 0,
    );
  }

  @override
  Future<InvestmentReturns> investments() async {
    final today = dateOnly(DateTime.now());
    InvestmentReturn series(String code, String name, double start, double step) {
      final points = <PricePoint>[];
      for (var i = 12; i >= 1; i--) {
        final month = DateTime(today.year, today.month - i + 1, 0);
        points.add(PricePoint(date: month, value: start + step * (12 - i)));
      }
      final first = points.first.value;
      final last = points.last.value;
      return InvestmentReturn(
        code: code,
        name: name,
        change: first == 0 ? null : (last - first) / first,
        startDate: points.first.date,
        endDate: points.last.date,
        history: points,
      );
    }

    return InvestmentReturns(
      items: [
        series('usd', 'Dolar (örnek)', 32, 0.45),
        series('eur', 'Euro (örnek)', 35, 0.4),
        series('gold', 'Gram altın (örnek)', 2400, 40),
        series('silver', 'Gram gümüş (örnek)', 28, 0.3),
        series('btc', 'Bitcoin (örnek)', 1800000, 25000),
        series('bist', 'BIST (örnek)', 9000, 80),
      ],
    );
  }
}

class OfflineFixedExpenseApi extends FixedExpenseApi {
  OfflineFixedExpenseApi(this.store) : super(Dio());

  final OfflineStore store;

  FixedExpenseItem _item(_Fixed row) {
    final today = dateOnly(DateTime.now());
    final monthStart = DateTime(today.year, today.month);
    final monthEnd = DateTime(today.year, today.month + 1, 0);
    final hits = occurrencesInRange(
      [
        FixedExpenseItem(
          id: row.id,
          name: row.name,
          amount: row.amount,
          kind: row.kind,
          dueDay: row.dueDay,
          frequency: row.frequency,
          dueMonth: row.dueMonth,
          dueWeekday: row.dueWeekday,
          isActive: row.isActive,
          autoRecord: row.autoRecord,
          category: store.category(row.categoryId),
          dueThisMonth: false,
          paid: false,
          dueOn: null,
          attention: null,
          payablePeriod: null,
        ),
      ],
      monthStart,
      monthEnd,
    );
    final dueOn = hits.isEmpty ? null : hits.first.date;
    final period = dueOn == null
        ? null
        : row.frequency == 'monthly'
            ? '${dueOn.year}-${dueOn.month.toString().padLeft(2, '0')}'
            : formatIsoDate(dueOn);
    final paid = period != null && row.paid.contains(period);
    final payable = dueOn != null && !dueOn.isAfter(today) && !paid ? period : null;
    return FixedExpenseItem(
      id: row.id,
      name: row.name,
      amount: row.amount,
      kind: row.kind,
      dueDay: row.dueDay,
      frequency: row.frequency,
      dueMonth: row.dueMonth,
      dueWeekday: row.dueWeekday,
      isActive: row.isActive,
      autoRecord: row.autoRecord,
      category: store.category(row.categoryId),
      dueThisMonth: dueOn != null,
      paid: paid,
      dueOn: dueOn,
      attention: null,
      payablePeriod: payable,
    );
  }

  @override
  Future<FixedExpenseList> list() async {
    final today = dateOnly(DateTime.now());
    final items = [for (final row in store.fixed) _item(row)];
    var due = 0;
    for (final item in items) {
      if (item.kind == 'expense' && item.dueThisMonth && !item.paid) due += item.amount.kurus;
    }
    final income = store.profile.monthlyIncome.kurus;
    return FixedExpenseList(
      month: '${today.year}-${today.month.toString().padLeft(2, '0')}',
      dueTotal: Money.fromKurus(due),
      incomeShare: income == 0 ? null : due / income,
      items: items,
    );
  }

  @override
  Future<FixedExpenseItem> save({
    String? id,
    required String name,
    required Money amount,
    required String categoryId,
    required String kind,
    int? dueDay,
    int? dueWeekday,
    required String frequency,
    int? dueMonth,
    required bool isActive,
    required bool autoRecord,
  }) async {
    if (id == null) {
      final row = _Fixed(
        id: store.nextId('fix'),
        name: name,
        amount: amount,
        kind: kind,
        dueDay: dueDay,
        dueWeekday: dueWeekday,
        frequency: frequency,
        dueMonth: dueMonth,
        isActive: isActive,
        autoRecord: autoRecord,
        categoryId: categoryId,
      );
      store.fixed.add(row);
      await store.persist();
      return _item(row);
    }
    final row = store.fixed.firstWhere((item) => item.id == id);
    row
      ..name = name
      ..amount = amount
      ..kind = kind
      ..dueDay = dueDay
      ..dueWeekday = dueWeekday
      ..frequency = frequency
      ..dueMonth = dueMonth
      ..isActive = isActive
      ..autoRecord = autoRecord
      ..categoryId = categoryId;
    await store.persist();
    return _item(row);
  }

  @override
  Future<void> delete(String id) async {
    store.fixed.removeWhere((item) => item.id == id);
    await store.persist();
  }

  @override
  Future<FixedExpenseItem> pay(String id, String period) async {
    final row = store.fixed.firstWhere((item) => item.id == id);
    row.paid.add(period);
    final parts = period.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = parts.length > 2 ? int.parse(parts[2]) : (row.dueDay ?? 1);
    store.transactions.add(
      _Tx(store.nextId('tx'), row.kind, row.categoryId, row.amount.kurus, DateTime(year, month, day), row.name),
    );
    await store.persist();
    return _item(row);
  }
}

class OfflineHabitApi extends HabitApi {
  OfflineHabitApi(this.store) : super(Dio());

  final OfflineStore store;

  HabitTypeItem _type(String id) => store.habitTypes.firstWhere((item) => item.id == id);

  HabitLogItem _log(_HabitLog row) => HabitLogItem(
        id: row.id,
        occurredOn: row.occurredOn,
        quantity: row.quantity,
        unitCost: Money.fromKurus(row.unitKurus),
        totalCost: Money.fromKurus(row.totalKurus),
        habitType: _type(row.typeId),
      );

  @override
  Future<List<HabitTypeItem>> types() async => store.habitTypes;

  @override
  Future<HabitTypeItem> createType({
    required String name,
    required String icon,
    required String unitLabel,
    Money? defaultUnitCost,
  }) async {
    final item = HabitTypeItem(
      id: store.nextId('habit'),
      name: name,
      icon: icon,
      unitLabel: unitLabel,
      defaultUnitCost: defaultUnitCost,
      isSystem: false,
    );
    store.habitTypes.add(item);
    await store.persist();
    return item;
  }

  @override
  Future<HabitLogPage> logs({DateTime? from, DateTime? to, String? cursor}) async {
    final matched = [
      for (final row in store.habitLogs)
        if ((from == null || !dateOnly(row.occurredOn).isBefore(dateOnly(from))) &&
            (to == null || !dateOnly(row.occurredOn).isAfter(dateOnly(to))))
          row,
    ]..sort((a, b) => b.occurredOn.compareTo(a.occurredOn));
    final start = int.tryParse(cursor ?? '') ?? 0;
    final page = matched.skip(start).take(100).toList();
    final next = start + page.length < matched.length ? '${start + page.length}' : null;
    return HabitLogPage(items: [for (final row in page) _log(row)], nextCursor: next);
  }

  @override
  Future<HabitLogItem> saveLog({
    String? id,
    required String habitTypeId,
    required DateTime occurredOn,
    required String quantity,
    required Money unitCost,
  }) async {
    if (id == null) {
      final row = _HabitLog(store.nextId('hlog'), habitTypeId, dateOnly(occurredOn), quantity, unitCost.kurus);
      store.habitLogs.add(row);
      await store.persist();
      return _log(row);
    }
    final index = store.habitLogs.indexWhere((row) => row.id == id);
    final next = _HabitLog(id, habitTypeId, dateOnly(occurredOn), quantity, unitCost.kurus);
    store.habitLogs[index] = next;
    await store.persist();
    return _log(next);
  }

  @override
  Future<void> deleteLog(String id) async {
    store.habitLogs.removeWhere((row) => row.id == id);
    await store.persist();
  }

  @override
  Future<HabitSummary> summary({required HabitChartPeriod period, required DateTime anchor}) async {
    final day = dateOnly(anchor);
    final DateTime start;
    final DateTime end;
    if (period == HabitChartPeriod.day) {
      start = day;
      end = day;
    } else if (period == HabitChartPeriod.week) {
      final range = periodRange(ReportPeriod.week, day);
      start = range.start;
      end = range.end;
    } else {
      final range = periodRange(ReportPeriod.month, day);
      start = range.start;
      end = range.end;
    }
    final rows = [
      for (final row in store.habitLogs)
        if (!dateOnly(row.occurredOn).isBefore(start) && !dateOnly(row.occurredOn).isAfter(end)) row,
    ];
    final total = rows.fold<int>(0, (sum, row) => sum + row.totalKurus);
    final byType = <String, int>{};
    for (final row in rows) {
      byType[row.typeId] = (byType[row.typeId] ?? 0) + row.totalKurus;
    }
    final income = store.profile.monthlyIncome.kurus;
    return HabitSummary(
      period: period,
      start: start,
      end: end,
      totalCost: Money.fromKurus(total),
      incomeShare: income == 0 ? null : total / income,
      annualizedCost: Money.fromKurus(period == HabitChartPeriod.day ? total * 365 : total * 12),
      series: [
        HabitBucket(label: '${start.day}', start: start, cost: Money.fromKurus(total), quantity: rows.length.toDouble()),
      ],
      byType: [
        for (final entry in byType.entries)
          HabitSlice(
            name: _type(entry.key).name,
            icon: _type(entry.key).icon,
            cost: Money.fromKurus(entry.value),
            share: total == 0 ? 0 : entry.value / total,
          ),
      ],
    );
  }
}

class OfflineMarketApi extends MarketApi {
  OfflineMarketApi(this.store) : super(Dio());

  final OfflineStore store;

  static final _catalog = <MarketItem>[
    for (final theme in const [
      ('theme_midnight_blue', 'Gece Mavisi'),
      ('theme_emerald', 'Zümrüt'),
      ('theme_amethyst', 'Ametist'),
      ('theme_copper', 'Bakır'),
      ('theme_rose', 'Gül'),
      ('theme_olive', 'Zeytin'),
      ('theme_fuchsia', 'Fuşya'),
      ('theme_maroon', 'Bordo'),
      ('theme_pine', 'Çam'),
      ('theme_forest', 'Orman'),
      ('theme_sea', 'Deniz'),
      ('theme_crimson', 'Kızıl'),
      ('theme_ink', 'Mürekkep'),
      ('theme_wine', 'Şarap'),
      ('theme_sky', 'Gökyüzü'),
      ('theme_lagoon', 'Lagün'),
    ])
      MarketItem(
        id: theme.$1,
        code: theme.$1,
        type: 'theme',
        name: theme.$2,
        description: 'Tema',
        price: 150,
        assetKey: theme.$1,
        owned: false,
        equipped: false,
      ),
    MarketItem(
      id: 'frame-gold',
      code: 'frame_gold',
      type: 'frame',
      name: 'Altın çerçeve',
      description: 'Çerçeve',
      price: 80,
      assetKey: 'frame_gold',
      owned: false,
      equipped: false,
    ),
    MarketItem(
      id: 'avatar-bee',
      code: 'avatar_bee',
      type: 'avatar',
      name: 'Arı',
      description: 'Fotoğraf',
      price: 60,
      assetKey: 'avatar_bee',
      owned: false,
      equipped: false,
    ),
    MarketItem(
      id: 'badge-start',
      code: 'badge_start',
      type: 'badge',
      name: 'İlk adım',
      description: 'Rozet',
      price: 40,
      assetKey: 'badge_start',
      owned: false,
      equipped: false,
    ),
    const MarketItem(
      id: 'streak-flame',
      code: 'streak_flame',
      type: 'streak_icon',
      name: 'Alev',
      description: 'Seri simgesi',
      price: 0,
      assetKey: 'streak_flame',
      owned: true,
      equipped: true,
    ),
  ];

  MarketItem _view(MarketItem item) {
    final owned = item.price == 0 || store.owned.contains(item.id);
    final equipped = store.equipped[item.type] == item.id;
    return item.copyWith(owned: owned, equipped: equipped);
  }

  @override
  Future<List<MarketItem>> items({String? type}) async {
    return [for (final item in _catalog) if (type == null || item.type == type) _view(item)];
  }

  @override
  Future<PurchaseResult> purchase(String id) async {
    final item = _catalog.firstWhere((row) => row.id == id);
    if (store.coins < item.price) {
      throw const ApiException(code: 'not_enough_coins', message: 'Yeterli coin yok.');
    }
    store.coins -= item.price;
    store.owned.add(item.id);
    await store.persist();
    return PurchaseResult(item: _view(item), coins: store.coins);
  }

  @override
  Future<Inventory> inventory() async => _inventory();

  Inventory _inventory() {
    MarketItem? slot(String type) {
      final id = store.equipped[type];
      if (id == null) return null;
      return _view(_catalog.firstWhere((item) => item.id == id));
    }

    final badges = [
      for (final item in _catalog)
        if (item.type == 'badge' && store.owned.contains(item.id)) _view(item),
    ];
    return Inventory(
      coins: store.coins,
      items: [for (final item in _catalog) if (item.price == 0 || store.owned.contains(item.id)) _view(item)],
      theme: slot('theme'),
      frame: slot('frame'),
      avatar: slot('avatar'),
      streakIcon: slot('streak_icon'),
      badges: badges,
    );
  }

  @override
  Future<Inventory> equip({required String slot, required String itemId}) async {
    store.equipped[slot] = itemId;
    store.owned.add(itemId);
    await store.persist();
    return _inventory();
  }
}

class OfflineStreakApi extends StreakApi {
  OfflineStreakApi(this.store) : super(Dio());

  final OfflineStore store;

  StreakSnapshot _snapshot({int awarded = 0, bool already = false}) {
    final days = store.checkins.map(parseIsoDate).toList()..sort();
    var current = 0;
    if (days.isNotEmpty) {
      var cursor = dateOnly(DateTime.now());
      if (!store.checkins.contains(formatIsoDate(cursor))) cursor = cursor.subtract(const Duration(days: 1));
      while (store.checkins.contains(formatIsoDate(cursor))) {
        current += 1;
        cursor = cursor.subtract(const Duration(days: 1));
      }
    }
    return StreakSnapshot(
      currentStreak: current,
      longestStreak: current,
      completedCycles: current ~/ 21,
      lastCheckinDate: days.isEmpty ? null : days.last,
      maxDays: 21,
      checkedInToday: store.checkins.contains(formatIsoDate(dateOnly(DateTime.now()))),
      coins: store.coins,
      awarded: awarded,
      bonus: 0,
      alreadyCheckedIn: already,
    );
  }

  @override
  Future<StreakSnapshot> current() async => _snapshot();

  @override
  Future<StreakSnapshot> checkIn() async {
    final today = formatIsoDate(dateOnly(DateTime.now()));
    if (store.checkins.contains(today)) return _snapshot(already: true);
    store.checkins.add(today);
    const award = 5;
    store.coins += award;
    await store.persist();
    return _snapshot(awarded: award);
  }

  @override
  Future<List<DateTime>> calendar(String month) async {
    final parts = month.split('-');
    final year = int.parse(parts[0]);
    final monthNumber = int.parse(parts[1]);
    return [
      for (final day in store.checkins)
        if (parseIsoDate(day).year == year && parseIsoDate(day).month == monthNumber) parseIsoDate(day),
    ];
  }

  @override
  Future<LedgerPage> ledger({String? cursor}) async {
    return LedgerPage(
      items: [
        LedgerEntry(
          id: 'seed',
          delta: store.coins,
          reason: 'Çevrimdışı deneme bakiyesi',
          balanceAfter: store.coins,
          createdAt: DateTime.now(),
        ),
      ],
      nextCursor: null,
    );
  }
}

class OfflineProgressApi extends ProgressApi {
  OfflineProgressApi(this.store) : super(Dio());

  final OfflineStore store;

  static const _advice = <AdviceItem>[
    AdviceItem(id: 'tip-buffer', milestoneLevel: 0, severity: 'info', title: 'Küçük bir tampon ayır', body: 'Gelir gelince, harcamadan önce küçük bir tutarı ayrı bir yerde tut. Bu tutar beklenmedik bir giderde kart borcuna düşmeni yavaşlatır.', locked: false),
    AdviceItem(id: 'tip-split', milestoneLevel: 0, severity: 'info', title: 'Geliri gelmeden böl', body: 'Maaş ya da ana gelir hesabına geçer geçmez, ihtiyaçlar, birikim ve serbest harcama için ayrı tutarlar belirle. Kalanı gün içinde karar vermek daha zordur.', locked: false),
    AdviceItem(id: 'tip-pay-yourself', milestoneLevel: 0, severity: 'info', title: 'Önce kendine ayır', body: 'Birikimi ay sonuna bırakırsan çoğu zaman harcanır. Gelir geldiğinde birikim payını ilk adımda ayırmak, kalan parayla yaşamayı kolaylaştırır.', locked: false),
    AdviceItem(id: 'tip-card', milestoneLevel: 0, severity: 'info', title: 'Kart borcunu büyütme', body: 'Kart, ertelediğin harcamadır. Ödeyemeyeceğin tutarı bir sonraki aya taşımak, faiz ve yeni alışverişle borcu büyütür. Yeni harcamadan önce mevcut borcu kapat.', locked: false),
    AdviceItem(id: 'tip-debt', milestoneLevel: 0, severity: 'info', title: 'Pahalı borcu önden kapat', body: 'Birden fazla borcun varsa önce faizi yüksek olanı küçült. Düşük faizli borcu bekletmek, yüksek faizli borcu bekletmekten daha ucuzdur.', locked: false),
    AdviceItem(id: 'tip-repeat', milestoneLevel: 0, severity: 'info', title: 'Tekrarlayan ödemeleri gör', body: 'Her ay kendiliğinden çıkan abonelik ve düzenli ödemeleri yan yana yaz. Kullanmadığın bir tanesini kapatmak, küçük bir harcamayı kısmaktan daha kalıcıdır.', locked: false),
    AdviceItem(id: 'tip-wait', milestoneLevel: 0, severity: 'info', title: 'Büyük alışverişi bir gün beklet', body: 'İhtiyaç olmayan büyük bir harcamayı bir gün ertele. Ertesi gün hâlâ aynı gerekçe duruyorsa al. Durmuyorsa o para sende kalır.', locked: false),
    AdviceItem(id: 'tip-bills', milestoneLevel: 0, severity: 'info', title: 'Faturaları aynı güne topla', body: 'Ödeme günlerini birbirine yakın tutmak, ay içinde sürpriz çıkmasını azaltır. Tarihi geçen bir fatura, unutulan paradan daha pahalıya gelir.', locked: false),
    AdviceItem(id: 'tip-compare', milestoneLevel: 0, severity: 'info', title: 'Aynı işi daha ucuza sor', body: 'Sigorta, internet, telefon ve benzeri düzenli hizmetlerde yılda bir kez aynı hizmetin fiyatını sor. Sadakat, her zaman en düşük fiyat demek değildir.', locked: false),
    AdviceItem(id: 'tip-track', milestoneLevel: 0, severity: 'info', title: 'Bir hafta yaz, sonra karar ver', body: 'Bir hafta boyunca harcamayı olur olmaz yaz. Hafta sonunda nerede biriktiğini görünce, kısmak istediğin yeri seçmek kolaylaşır.', locked: false),
  ];

  Future<void> _award(String id, int reward) async {
    if (store.unlockedAchievements.contains(id)) return;
    store.unlockedAchievements.add(id);
    store.coins += reward;
    await store.persist();
  }

  @override
  Future<AchievementList> achievements() async {
    if (store.transactions.isNotEmpty) await _award('first-tx', 10);
    if (store.checkins.isNotEmpty) await _award('first-streak', 5);
    AchievementItem item(String id, String name, String description, int reward) => AchievementItem(
          id: id,
          code: id,
          name: name,
          description: description,
          rewardCoins: reward,
          unlocked: store.unlockedAchievements.contains(id),
          badgeAssetKey: null,
        );
    return AchievementList(
      coins: store.coins,
      items: [
        item('first-tx', 'İlk kayıt', 'Bir gelir ya da gider kaydı ekle.', 10),
        item('first-streak', 'İlk seri', 'Bugünkü seri girişini yap.', 5),
      ],
    );
  }

  @override
  Future<MilestoneList> milestones() async {
    MilestoneItem item(String id, int order, String name, int price) {
      final unlocked = store.unlockedMilestones.contains(id);
      final previousOpen = order == 1 || store.unlockedMilestones.contains('mile-${order - 1}');
      return MilestoneItem(
        id: id,
        code: id,
        orderIndex: order,
        name: name,
        description: 'Çevrimdışı deneme kilidi',
        priceCoins: price,
        unlocked: unlocked,
        available: !unlocked && previousOpen && store.coins >= price,
      );
    }

    return MilestoneList(
      coins: store.coins,
      items: [
        item('mile-1', 1, 'İlk kilit', 20),
        item('mile-2', 2, 'İkinci kilit', 40),
      ],
    );
  }

  @override
  Future<UnlockResult> unlock(String id) async {
    final list = await milestones();
    final item = list.items.firstWhere((row) => row.id == id);
    if (!item.available) {
      throw const ApiException(code: 'locked', message: 'Bu kilit şu an açılamaz.');
    }
    store.coins -= item.priceCoins;
    store.unlockedMilestones.add(id);
    await store.persist();
    final updated = item.copyUnlocked();
    return UnlockResult(coins: store.coins, item: updated);
  }

  @override
  Future<AdviceList> advice() async {
    return const AdviceList(
      disclaimer: 'Yatırım tavsiyesi değildir. Genel hatırlatmalardır.',
      items: _advice,
    );
  }
}

extension on MilestoneItem {
  MilestoneItem copyUnlocked() => MilestoneItem(
        id: id,
        code: code,
        orderIndex: orderIndex,
        name: name,
        description: description,
        priceCoins: priceCoins,
        unlocked: true,
        available: false,
      );
}
