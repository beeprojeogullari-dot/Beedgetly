import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../transactions/data/transaction_models.dart';

const turkishWeekdays = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

const turkishMonths = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

class FixedExpenseItem {
  const FixedExpenseItem({
    required this.id,
    required this.name,
    required this.amount,
    required this.kind,
    required this.dueDay,
    required this.frequency,
    required this.dueMonth,
    required this.dueWeekday,
    required this.isActive,
    required this.autoRecord,
    required this.category,
    required this.dueThisMonth,
    required this.paid,
    required this.dueOn,
    required this.attention,
    required this.payablePeriod,
  });

  final String id;
  final String name;
  final Money amount;
  final String kind;
  final int? dueDay;
  final String frequency;
  final int? dueMonth;
  final int? dueWeekday;
  final bool isActive;
  final bool autoRecord;
  final CategoryItem category;
  final bool dueThisMonth;
  final bool paid;
  final DateTime? dueOn;
  final String? attention;
  final String? payablePeriod;

  bool get isYearly => frequency == 'yearly';

  bool get isIncome => kind == 'income';

  String get scheduleLabel {
    if (frequency == 'weekly' && dueWeekday != null) {
      return 'Her ${turkishWeekdays[dueWeekday! - 1]}';
    }
    if (isYearly && dueMonth != null && dueDay != null) {
      return 'Her yıl $dueDay ${turkishMonths[dueMonth! - 1]}';
    }
    return 'Her ayın $dueDay. günü';
  }

  factory FixedExpenseItem.fromJson(Map<String, dynamic> json) => FixedExpenseItem(
        id: json['id'] as String,
        name: json['name'] as String,
        amount: Money.fromApi(json['amount']),
        kind: json['kind'] as String? ?? 'expense',
        dueDay: json['due_day'] as int?,
        frequency: json['frequency'] as String,
        dueMonth: json['due_month'] as int?,
        dueWeekday: json['due_weekday'] as int?,
        isActive: json['is_active'] as bool,
        autoRecord: json['auto_record'] as bool? ?? false,
        category: CategoryItem.fromJson(json['category'] as Map<String, dynamic>),
        dueThisMonth: json['due_this_month'] as bool,
        paid: json['paid'] as bool,
        dueOn: json['due_on'] == null ? null : parseIsoDate(json['due_on'] as String),
        attention: json['attention'] as String?,
        payablePeriod: json['payable_period'] as String?,
      );
}

class FixedExpenseList {
  const FixedExpenseList({
    required this.month,
    required this.dueTotal,
    required this.incomeShare,
    required this.items,
  });

  final String month;
  final Money dueTotal;
  final double? incomeShare;
  final List<FixedExpenseItem> items;

  factory FixedExpenseList.fromJson(Map<String, dynamic> json) => FixedExpenseList(
        month: json['month'] as String,
        dueTotal: Money.fromApi(json['due_total']),
        incomeShare: json['income_share'] == null ? null : double.parse(json['income_share'].toString()),
        items: [
          for (final item in json['items'] as List)
            FixedExpenseItem.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
      );
}
