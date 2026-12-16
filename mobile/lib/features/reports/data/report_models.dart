import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../transactions/data/category_style.dart';
import 'report_period.dart';

final _shareFormat = NumberFormat.decimalPercentPattern(locale: 'tr_TR', decimalDigits: 1);

String formatShare(double share) => _shareFormat.format(share);

class CategorySlice {
  const CategorySlice({
    required this.categoryId,
    required this.name,
    required this.colorHex,
    required this.amount,
    required this.share,
  });

  final String categoryId;
  final String name;
  final String colorHex;
  final Money amount;
  final double share;

  Color get color => colorFromHex(colorHex);

  factory CategorySlice.fromJson(Map<String, dynamic> json) => CategorySlice(
        categoryId: json['category_id'] as String,
        name: json['name'] as String,
        colorHex: json['color'] as String,
        amount: Money.fromApi(json['amount']),
        share: double.parse(json['share'].toString()),
      );
}

class ReportBucket {
  const ReportBucket({
    required this.label,
    required this.start,
    required this.end,
    required this.income,
    required this.expense,
  });

  final String label;
  final DateTime start;
  final DateTime end;
  final Money income;
  final Money expense;

  factory ReportBucket.fromJson(Map<String, dynamic> json) => ReportBucket(
        label: json['label'] as String,
        start: parseIsoDate(json['start'] as String),
        end: parseIsoDate(json['end'] as String),
        income: Money.fromApi(json['income']),
        expense: Money.fromApi(json['expense']),
      );
}

class ReportSummary {
  const ReportSummary({
    required this.period,
    required this.anchor,
    required this.start,
    required this.end,
    required this.income,
    required this.expense,
    required this.net,
    required this.savingsRate,
    required this.series,
    required this.netSeries,
    required this.expenseCategories,
    required this.incomeCategories,
  });

  final ReportPeriod period;
  final DateTime anchor;
  final DateTime start;
  final DateTime end;
  final Money income;
  final Money expense;
  final Money net;
  final double? savingsRate;
  final List<ReportBucket> series;
  final List<Money> netSeries;
  final List<CategorySlice> expenseCategories;
  final List<CategorySlice> incomeCategories;

  bool get isEmpty => income.kurus == 0 && expense.kurus == 0;

  String get savingsLabel {
    final rate = savingsRate;
    if (rate == null) return '—';
    return formatShare(rate);
  }

  factory ReportSummary.fromJson(Map<String, dynamic> json) {
    final period = switch (json['period'] as String) {
      'week' => ReportPeriod.week,
      'year' => ReportPeriod.year,
      _ => ReportPeriod.month,
    };
    return ReportSummary(
      period: period,
      anchor: parseIsoDate(json['anchor'] as String),
      start: parseIsoDate(json['start'] as String),
      end: parseIsoDate(json['end'] as String),
      income: Money.fromApi(json['income']),
      expense: Money.fromApi(json['expense']),
      net: Money.fromApi(json['net']),
      savingsRate: json['savings_rate'] == null ? null : double.parse(json['savings_rate'].toString()),
      series: [
        for (final item in json['series'] as List)
          ReportBucket.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      netSeries: [
        for (final item in json['net_series'] as List) Money.fromApi(item),
      ],
      expenseCategories: [
        for (final item in json['expense_categories'] as List)
          CategorySlice.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      incomeCategories: [
        for (final item in json['income_categories'] as List)
          CategorySlice.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
    );
  }
}

class MarketSnapshot {
  const MarketSnapshot({
    required this.usd,
    required this.eur,
    required this.fxDate,
    required this.inflationPercent,
    required this.inflationMonth,
    required this.policyRate,
    required this.rateDate,
    this.usdChange,
    this.eurChange,
    this.inflationChange,
    this.rateChange,
  });

  final double usd;
  final double eur;
  final DateTime fxDate;
  final double inflationPercent;
  final DateTime inflationMonth;
  final double policyRate;
  final DateTime rateDate;

  /// Percent change against about one month earlier.
  final double? usdChange;
  final double? eurChange;
  final double? rateChange;

  /// Monthly inflation minus the previous month's monthly inflation.
  final double? inflationChange;

  static double? _optional(Object? value) => value == null ? null : double.parse(value.toString());

  factory MarketSnapshot.fromJson(Map<String, dynamic> json) => MarketSnapshot(
        usd: double.parse(json['usd'].toString()),
        eur: double.parse(json['eur'].toString()),
        fxDate: parseIsoDate(json['fx_date'] as String),
        inflationPercent: double.parse(json['inflation_percent'].toString()),
        inflationMonth: parseIsoDate(json['inflation_month'] as String),
        policyRate: double.parse(json['policy_rate'].toString()),
        rateDate: parseIsoDate(json['rate_date'] as String),
        usdChange: _optional(json['usd_change']),
        eurChange: _optional(json['eur_change']),
        inflationChange: _optional(json['inflation_change']),
        rateChange: _optional(json['rate_change']),
      );
}

class PricePoint {
  const PricePoint({required this.date, required this.value});

  final DateTime date;
  final double value;

  factory PricePoint.fromJson(Map<String, dynamic> json) => PricePoint(
        date: parseIsoDate(json['date'] as String),
        value: double.parse(json['value'].toString()),
      );
}

class InvestmentReturn {
  const InvestmentReturn({
    required this.code,
    required this.name,
    required this.change,
    required this.startDate,
    required this.endDate,
    this.history = const [],
  });

  final String code;
  final String name;
  final double? change;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<PricePoint> history;

  factory InvestmentReturn.fromJson(Map<String, dynamic> json) => InvestmentReturn(
        code: json['code'] as String,
        name: json['name'] as String,
        change: json['change'] == null ? null : double.parse(json['change'].toString()),
        startDate: json['start_date'] == null ? null : parseIsoDate(json['start_date'] as String),
        endDate: json['end_date'] == null ? null : parseIsoDate(json['end_date'] as String),
        history: [
          for (final point in json['history'] as List? ?? const [])
            PricePoint.fromJson(Map<String, dynamic>.from(point as Map)),
        ],
      );
}

class InvestmentReturns {
  const InvestmentReturns({required this.items});

  final List<InvestmentReturn> items;

  factory InvestmentReturns.fromJson(Map<String, dynamic> json) => InvestmentReturns(
        items: [
          for (final item in json['items'] as List)
            InvestmentReturn.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
      );
}
