import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';

enum HabitChartPeriod { day, week, month }

extension HabitChartPeriodApi on HabitChartPeriod {
  String get apiValue => switch (this) {
        HabitChartPeriod.day => 'day',
        HabitChartPeriod.week => 'week',
        HabitChartPeriod.month => 'month',
      };
}

class HabitTypeItem {
  const HabitTypeItem({
    required this.id,
    required this.name,
    required this.icon,
    required this.unitLabel,
    required this.defaultUnitCost,
    required this.isSystem,
  });

  final String id;
  final String name;
  final String icon;
  final String unitLabel;
  final Money? defaultUnitCost;
  final bool isSystem;

  factory HabitTypeItem.fromJson(Map<String, dynamic> json) => HabitTypeItem(
        id: json['id'] as String,
        name: json['name'] as String,
        icon: json['icon'] as String,
        unitLabel: json['unit_label'] as String,
        defaultUnitCost: json['default_unit_cost'] == null ? null : Money.fromApi(json['default_unit_cost']),
        isSystem: json['is_system'] as bool,
      );
}

class HabitLogItem {
  const HabitLogItem({
    required this.id,
    required this.occurredOn,
    required this.quantity,
    required this.unitCost,
    required this.totalCost,
    required this.habitType,
  });

  final String id;
  final DateTime occurredOn;
  final String quantity;
  final Money unitCost;
  final Money totalCost;
  final HabitTypeItem habitType;

  factory HabitLogItem.fromJson(Map<String, dynamic> json) => HabitLogItem(
        id: json['id'] as String,
        occurredOn: parseIsoDate(json['occurred_on'] as String),
        quantity: json['quantity'].toString(),
        unitCost: Money.fromApi(json['unit_cost']),
        totalCost: Money.fromApi(json['total_cost']),
        habitType: HabitTypeItem.fromJson(json['habit_type'] as Map<String, dynamic>),
      );
}

class HabitBucket {
  const HabitBucket({
    required this.label,
    required this.start,
    required this.cost,
    required this.quantity,
  });

  final String label;
  final DateTime start;
  final Money cost;
  final double quantity;

  factory HabitBucket.fromJson(Map<String, dynamic> json) => HabitBucket(
        label: json['label'] as String,
        start: parseIsoDate(json['start'] as String),
        cost: Money.fromApi(json['cost']),
        quantity: double.parse(json['quantity'].toString()),
      );
}

class HabitSlice {
  const HabitSlice({
    required this.name,
    required this.icon,
    required this.cost,
    required this.share,
  });

  final String name;
  final String icon;
  final Money cost;
  final double share;

  factory HabitSlice.fromJson(Map<String, dynamic> json) => HabitSlice(
        name: json['name'] as String,
        icon: json['icon'] as String,
        cost: Money.fromApi(json['cost']),
        share: double.parse(json['share'].toString()),
      );
}

class HabitSummary {
  const HabitSummary({
    required this.period,
    required this.start,
    required this.end,
    required this.totalCost,
    required this.incomeShare,
    required this.annualizedCost,
    required this.series,
    required this.byType,
  });

  final HabitChartPeriod period;
  final DateTime start;
  final DateTime end;
  final Money totalCost;
  final double? incomeShare;
  final Money annualizedCost;
  final List<HabitBucket> series;
  final List<HabitSlice> byType;

  bool get isEmpty => totalCost.kurus == 0;

  factory HabitSummary.fromJson(Map<String, dynamic> json) {
    final period = switch (json['period'] as String) {
      'week' => HabitChartPeriod.week,
      'month' => HabitChartPeriod.month,
      _ => HabitChartPeriod.day,
    };
    return HabitSummary(
      period: period,
      start: parseIsoDate(json['start'] as String),
      end: parseIsoDate(json['end'] as String),
      totalCost: Money.fromApi(json['total_cost']),
      incomeShare: json['income_share'] == null ? null : double.parse(json['income_share'].toString()),
      annualizedCost: Money.fromApi(json['annualized_cost']),
      series: [
        for (final item in json['series'] as List) HabitBucket.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      byType: [
        for (final item in json['by_type'] as List) HabitSlice.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
    );
  }
}

/// Accepts `2`, `1,5`, `0,25`.
double? tryParseQuantity(String input) {
  final text = input.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
  final value = double.tryParse(text);
  if (value == null || value <= 0) return null;
  return value;
}

String quantityToApi(double value) => value.toStringAsFixed(2);
