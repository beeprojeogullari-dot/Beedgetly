import '../../transactions/data/transaction_models.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';

class DayTotal {
  const DayTotal({required this.day, required this.income, required this.expense});

  final DateTime day;
  final Money income;
  final Money expense;

  bool get isEmpty => income.kurus == 0 && expense.kurus == 0;
}

/// One bucket per calendar day from [start] through [end], missing days as zero.
List<DayTotal> buildDailySeries(List<TransactionItem> items, DateTime start, DateTime end) {
  final first = dateOnly(start);
  final last = dateOnly(end);
  final days = <DateTime>[];
  var cursor = first;
  while (!cursor.isAfter(last)) {
    days.add(cursor);
    cursor = cursor.add(const Duration(days: 1));
  }

  final income = {for (final day in days) day: 0};
  final expense = {for (final day in days) day: 0};
  for (final item in items) {
    final day = dateOnly(item.occurredOn);
    if (!income.containsKey(day)) continue;
    if (item.isIncome) {
      income[day] = income[day]! + item.amount.kurus;
    } else {
      expense[day] = expense[day]! + item.amount.kurus;
    }
  }

  return [
    for (final day in days)
      DayTotal(
        day: day,
        income: Money.fromKurus(income[day]!),
        expense: Money.fromKurus(expense[day]!),
      ),
  ];
}
