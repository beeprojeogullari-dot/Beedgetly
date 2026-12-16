import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/app_state.dart';
import '../data/fixed_expense_api.dart';
import '../data/fixed_expense_models.dart';
import '../domain/occurrences.dart';

class FixedExpenseCalendarScreen extends ConsumerStatefulWidget {
  const FixedExpenseCalendarScreen({super.key});

  @override
  ConsumerState<FixedExpenseCalendarScreen> createState() => _FixedExpenseCalendarScreenState();
}

class _FixedExpenseCalendarScreenState extends ConsumerState<FixedExpenseCalendarScreen> {
  List<FixedExpenseItem> _items = [];
  DateTime _focused = dateOnly(DateTime.now());
  DateTime _selected = dateOnly(DateTime.now());
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await ref.read(fixedExpenseApiProvider).list();
      if (!mounted) return;
      setState(() {
        _items = list.items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Map<DateTime, List<Occurrence>> _daysInView(DateTime focused) {
    final start = DateTime(focused.year, focused.month, 1).subtract(const Duration(days: 7));
    final end = DateTime(focused.year, focused.month + 1, 7);
    final byDay = <DateTime, List<Occurrence>>{};
    for (final occurrence in occurrencesInRange(_items, start, end)) {
      byDay.putIfAbsent(occurrence.date, () => []).add(occurrence);
    }
    return byDay;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final today = dateOnly(DateTime.now());
    final byDay = _daysInView(_focused);
    List<Occurrence> onDay(DateTime day) => byDay[dateOnly(day)] ?? const [];
    final selected = onDay(_selected);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Takvim',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? AppErrorView(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    TableCalendar<Occurrence>(
                      locale: 'tr_TR',
                      firstDay: DateTime(today.year - 1),
                      lastDay: DateTime(today.year + 2, 12, 31),
                      focusedDay: _focused,
                      selectedDayPredicate: (day) => dateOnly(day) == _selected,
                      currentDay: today,
                      startingDayOfWeek: StartingDayOfWeek.monday,
                      rowHeight: 78,
                      headerStyle: HeaderStyle(
                        formatButtonVisible: false,
                        titleCentered: true,
                        titleTextStyle: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w700),
                        leftChevronIcon: const Icon(Icons.chevron_left, color: Colors.white),
                        rightChevronIcon: const Icon(Icons.chevron_right, color: Colors.white),
                      ),
                      daysOfWeekStyle: DaysOfWeekStyle(
                        weekdayStyle: TextStyle(color: colors.textMuted),
                        weekendStyle: TextStyle(color: colors.textMuted),
                      ),
                      calendarStyle: CalendarStyle(
                        outsideDaysVisible: false,
                        defaultTextStyle: TextStyle(color: colors.textPrimary),
                        weekendTextStyle: TextStyle(color: colors.textPrimary),
                        todayTextStyle: TextStyle(color: colors.onPrimary, fontWeight: FontWeight.w700),
                        todayDecoration: BoxDecoration(color: colors.primary, shape: BoxShape.circle),
                        selectedDecoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.primary, width: 1.5),
                        ),
                        selectedTextStyle: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w700),
                      ),
                      eventLoader: onDay,
                      calendarBuilders: CalendarBuilders(
                        defaultBuilder: (context, day, focused) => _DayCell(day: day, items: onDay(day), colors: colors),
                        todayBuilder: (context, day, focused) =>
                            _DayCell(day: day, items: onDay(day), colors: colors, today: true),
                        selectedBuilder: (context, day, focused) =>
                            _DayCell(day: day, items: onDay(day), colors: colors, selected: true),
                        markerBuilder: (context, day, events) => const SizedBox.shrink(),
                      ),
                      onDaySelected: (selected, focused) => setState(() {
                        _selected = dateOnly(selected);
                        _focused = focused;
                      }),
                      onPageChanged: (focused) => setState(() => _focused = focused),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      color: colors.surface,
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: colors.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_selected.day} ${turkishMonths[_selected.month - 1]}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            if (selected.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text('Bu gün için düzenli işlem yok', style: TextStyle(color: colors.textMuted)),
                              )
                            else
                              for (final occurrence in selected)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(occurrence.item.name),
                                  trailing: Text(
                                    occurrence.item.amount.format(),
                                    style: TextStyle(
                                      color: occurrence.item.isIncome ? colors.income : colors.expense,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(occurrence.item.isIncome ? 'Gelir' : 'Gider'),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.items,
    required this.colors,
    this.today = false,
    this.selected = false,
  });

  final DateTime day;
  final List<Occurrence> items;
  final AppColors colors;
  final bool today;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final shown = items.take(2).toList();
    final extra = items.length - shown.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: today ? colors.primary : null,
              shape: BoxShape.circle,
              border: selected && !today ? Border.all(color: colors.primary) : null,
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                color: today ? colors.onPrimary : colors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          for (final occurrence in shown)
            Text(
              occurrence.item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9,
                color: occurrence.item.isIncome ? colors.income : colors.expense,
              ),
            ),
          if (extra > 0) Text('+$extra', style: TextStyle(fontSize: 9, color: colors.textMuted)),
        ],
      ),
    );
  }
}
