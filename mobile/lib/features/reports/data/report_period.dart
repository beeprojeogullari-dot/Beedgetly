import '../../../core/utils/dates.dart';

enum ReportPeriod { week, month, year }

extension ReportPeriodApi on ReportPeriod {
  String get apiValue => switch (this) {
        ReportPeriod.week => 'week',
        ReportPeriod.month => 'month',
        ReportPeriod.year => 'year',
      };
}

class PeriodRange {
  const PeriodRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;
}

/// Inclusive range. Weeks start on Monday, matching the backend.
PeriodRange periodRange(ReportPeriod period, DateTime anchor) {
  final day = dateOnly(anchor);
  switch (period) {
    case ReportPeriod.week:
      final start = day.subtract(Duration(days: day.weekday - 1));
      return PeriodRange(start: start, end: start.add(const Duration(days: 6)));
    case ReportPeriod.month:
      return PeriodRange(
        start: DateTime(day.year, day.month),
        end: DateTime(day.year, day.month + 1, 0),
      );
    case ReportPeriod.year:
      return PeriodRange(start: DateTime(day.year), end: DateTime(day.year, 12, 31));
  }
}

String formatPeriodTitle(ReportPeriod period, DateTime start, DateTime end) {
  return switch (period) {
    ReportPeriod.week => '${formatDateTr(start)} – ${formatDateTr(end)}',
    ReportPeriod.month => formatMonthTr(start),
    ReportPeriod.year => '${start.year}',
  };
}

DateTime shiftAnchor(ReportPeriod period, DateTime anchor, int delta) {
  final shown = periodRange(period, anchor);
  return switch (period) {
    ReportPeriod.week => shown.start.add(Duration(days: 7 * delta)),
    ReportPeriod.month => DateTime(shown.start.year, shown.start.month + delta),
    ReportPeriod.year => DateTime(shown.start.year + delta),
  };
}

bool canGoForward(ReportPeriod period, DateTime anchor, DateTime today) {
  final shown = periodRange(period, anchor);
  final current = periodRange(period, today);
  return shown.start.isBefore(current.start);
}

bool canGoBack(ReportPeriod period, DateTime anchor) {
  return periodRange(period, anchor).start.isAfter(DateTime(2000));
}
