import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/api/api_client.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/app_state.dart';
import '../../auth/data/session_controller.dart';
import '../../market/data/market_api.dart';
import '../../market/presentation/market_style.dart';
import '../data/streak_api.dart';
import '../data/streak_models.dart';

class StreakScreen extends ConsumerStatefulWidget {
  const StreakScreen({super.key});

  @override
  ConsumerState<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends ConsumerState<StreakScreen> {
  StreakSnapshot? _streak;
  Set<DateTime> _days = {};
  String _iconKey = 'streak_flame';
  DateTime _focused = dateOnly(DateTime.now());
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = _streak == null;
      _error = null;
    });
    try {
      final api = ref.read(streakApiProvider);
      final streak = await api.checkIn();
      final days = await api.calendar(_monthKey(_focused));
      var iconKey = _iconKey;
      try {
        iconKey = (await ref.read(marketApiProvider).inventory()).streakIcon?.assetKey ?? iconKey;
      } catch (_) {}
      if (!mounted) return;
      ref.read(sessionProvider).setCoins(streak.coins);
      setState(() {
        _streak = streak;
        _days = days.map(dateOnly).toSet();
        _iconKey = iconKey;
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

  Future<void> _loadMonth(DateTime focused) async {
    final next = dateOnly(focused);
    if (next.year == _focused.year && next.month == _focused.month && _days.isNotEmpty) {
      setState(() => _focused = next);
      return;
    }
    setState(() => _focused = DateTime(next.year, next.month));
    try {
      final days = await ref.read(streakApiProvider).calendar(_monthKey(next));
      if (!mounted) return;
      setState(() => _days = days.map(dateOnly).toSet());
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiException.from(error).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final today = dateOnly(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seri'),
        actions: [
          IconButton(
            tooltip: 'Hareketler',
            onPressed: () => context.push('/coins'),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
        ],
      ),
      body: _loading
          ? const AppLoading()
          : _error != null && _streak == null
              ? AppErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      _Hero(streak: _streak!, assetKey: _iconKey),
                      const SizedBox(height: 16),
                      _Cycle(streak: _streak!),
                      const SizedBox(height: 8),
                      Text(
                        'En uzun seri ${_streak!.longestStreak} gün · Tamamlanan döngü ${_streak!.completedCycles}',
                        style: TextStyle(color: colors.textMuted),
                      ),
                      const SizedBox(height: 16),
                      TableCalendar<bool>(
                        locale: 'tr_TR',
                        firstDay: DateTime(2000),
                        lastDay: DateTime(today.year, today.month + 1, 0),
                        focusedDay: _focused,
                        currentDay: today,
                        startingDayOfWeek: StartingDayOfWeek.monday,
                        headerStyle: HeaderStyle(
                          formatButtonVisible: false,
                          titleCentered: true,
                          titleTextStyle: TextStyle(color: colors.textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
                          leftChevronIcon: Icon(Icons.chevron_left, color: colors.textPrimary),
                          rightChevronIcon: Icon(Icons.chevron_right, color: colors.textPrimary),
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
                        ),
                        eventLoader: (day) => _days.contains(dateOnly(day)) ? const [true] : const [],
                        calendarBuilders: CalendarBuilders(
                          defaultBuilder: (context, day, focused) => _dayCell(day, today, colors, isToday: false),
                          todayBuilder: (context, day, focused) => _dayCell(day, today, colors, isToday: true),
                          markerBuilder: (context, day, events) => const SizedBox.shrink(),
                        ),
                        onPageChanged: (focused) => Future.microtask(() => _loadMonth(focused)),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(_error!, style: TextStyle(color: colors.expense)),
                      ],
                      const SizedBox(height: 8),
                      TextButton(
                        style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                        onPressed: () => context.push('/coins'),
                        child: Text('${AppStrings.currencyTitle} hareketleri'),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _dayCell(DateTime day, DateTime today, AppColors colors, {required bool isToday}) {
    final date = dateOnly(day);
    final checked = _days.contains(date);
    DateTime? first;
    for (final marked in _days) {
      if (first == null || marked.isBefore(first)) first = marked;
    }
    final missed = !checked && first != null && date.isAfter(first) && date.isBefore(today);
    final bg = checked ? colors.primary : (isToday ? colors.surfaceAlt : null);
    final fg = checked ? colors.onPrimary : (missed ? colors.textMuted : colors.textPrimary);
    return Center(
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: isToday && !checked ? Border.all(color: colors.primary, width: 1.5) : null,
        ),
        child: checked
            ? Icon(marketIcon(_iconKey, stage: 2), size: 18, color: fg)
            : Text('${day.day}', style: TextStyle(color: fg, fontWeight: isToday ? FontWeight.w700 : FontWeight.w500)),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.streak, required this.assetKey});

  final StreakSnapshot streak;
  final String assetKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final size = switch (streak.stage) {
      3 => 112.0,
      2 => 92.0,
      1 => 72.0,
      _ => 64.0,
    };
    final color = switch (streak.stage) {
      0 => colors.textMuted,
      3 => colors.warning,
      _ => colors.primary,
    };
    return Column(
      children: [
        AnimatedScale(
          scale: streak.stage == 0 ? 0.92 : 1,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          child: Icon(
            marketIcon(assetKey, stage: streak.stage),
            size: size,
            color: color,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${streak.currentStreak} / ${streak.maxDays}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ],
    );
  }
}

class _Cycle extends StatelessWidget {
  const _Cycle({required this.streak});

  final StreakSnapshot streak;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (var day = 1; day <= streak.maxDays; day++)
          DecoratedBox(
            decoration: BoxDecoration(
              color: day <= streak.currentStreak ? colors.primary : colors.surfaceAlt,
              shape: BoxShape.circle,
              border: (day == 7 || day == 14 || day == 21)
                  ? Border.all(color: colors.warning, width: 2)
                  : null,
            ),
            child: Center(
              child: Text(
                '$day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: day <= streak.currentStreak ? colors.onPrimary : colors.textMuted,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String _monthKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  return '${date.year}-$month';
}
