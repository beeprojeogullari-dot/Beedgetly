import 'package:flutter/material.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import 'category_style.dart';

class CategoryItem {
  const CategoryItem({
    required this.id,
    required this.kind,
    required this.name,
    required this.icon,
    required this.colorHex,
    required this.isSystem,
  });

  final String id;
  final String kind;
  final String name;
  final String icon;
  final String colorHex;
  final bool isSystem;

  Color get color => colorFromHex(colorHex);

  factory CategoryItem.fromJson(Map<String, dynamic> json) => CategoryItem(
        id: json['id'] as String,
        kind: json['kind'] as String,
        name: json['name'] as String,
        icon: json['icon'] as String,
        colorHex: json['color'] as String,
        isSystem: json['is_system'] as bool,
      );
}

class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.kind,
    required this.amount,
    required this.occurredOn,
    required this.note,
    required this.category,
  });

  final String id;
  final String kind;
  final Money amount;
  final DateTime occurredOn;
  final String? note;
  final CategoryItem category;

  bool get isIncome => kind == 'income';

  factory TransactionItem.fromJson(Map<String, dynamic> json) => TransactionItem(
        id: json['id'] as String,
        kind: json['kind'] as String,
        amount: Money.fromApi(json['amount']),
        occurredOn: parseIsoDate(json['occurred_on'] as String),
        note: json['note'] as String?,
        category: CategoryItem.fromJson(json['category'] as Map<String, dynamic>),
      );
}

class TransactionPage {
  const TransactionPage({
    required this.items,
    required this.nextCursor,
    required this.income,
    required this.expense,
  });

  final List<TransactionItem> items;
  final String? nextCursor;
  final Money income;
  final Money expense;

  Money get net => income - expense;

  factory TransactionPage.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'] as Map<String, dynamic>;
    return TransactionPage(
      items: [
        for (final item in json['items'] as List)
          TransactionItem.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor: json['next_cursor'] as String?,
      income: Money.fromApi(totals['income']),
      expense: Money.fromApi(totals['expense']),
    );
  }
}
