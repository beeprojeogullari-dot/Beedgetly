import '../../../core/utils/dates.dart';
import '../data/fixed_expense_models.dart';

class Occurrence {
  const Occurrence({required this.date, required this.item});

  final DateTime date;
  final FixedExpenseItem item;
}

/// Recurring dates between [from] and [to], inclusive. Short months clamp day 29–31 to the last day.
List<Occurrence> occurrencesInRange(List<FixedExpenseItem> items, DateTime from, DateTime to) {
  final start = dateOnly(from);
  final end = dateOnly(to);
  if (end.isBefore(start)) return const [];
  final found = <Occurrence>[];
  for (final item in items) {
    if (!item.isActive) continue;
    if (item.frequency == 'weekly' && item.dueWeekday != null) {
      var day = start;
      while (day.weekday != item.dueWeekday) {
        day = dateOnly(day.add(const Duration(days: 1)));
        if (day.isAfter(end)) break;
      }
      while (!day.isAfter(end)) {
        found.add(Occurrence(date: day, item: item));
        day = dateOnly(day.add(const Duration(days: 7)));
      }
    } else if (item.frequency == 'yearly' && item.dueMonth != null && item.dueDay != null) {
      for (var year = start.year; year <= end.year; year++) {
        final day = _clamped(year, item.dueMonth!, item.dueDay!);
        if (!day.isBefore(start) && !day.isAfter(end)) found.add(Occurrence(date: day, item: item));
      }
    } else if (item.dueDay != null) {
      var cursor = DateTime(start.year, start.month);
      final last = DateTime(end.year, end.month);
      while (!cursor.isAfter(last)) {
        final day = _clamped(cursor.year, cursor.month, item.dueDay!);
        if (!day.isBefore(start) && !day.isAfter(end)) found.add(Occurrence(date: day, item: item));
        cursor = DateTime(cursor.year, cursor.month + 1);
      }
    }
  }
  found.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.item.name.compareTo(b.item.name);
  });
  return found;
}

DateTime _clamped(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > last ? last : day);
}

/// Monthly cost of an expense. Income items are ignored by the caller.
double monthlyEquivalentKurus(FixedExpenseItem item) {
  final kurus = item.amount.kurus.toDouble();
  return switch (item.frequency) {
    'weekly' => kurus * 52 / 12,
    'yearly' => kurus / 12,
    _ => kurus,
  };
}
