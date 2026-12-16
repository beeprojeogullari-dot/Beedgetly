import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/fixed_expenses/data/fixed_expense_api.dart';
import '../../features/fixed_expenses/domain/occurrences.dart';
import '../../features/streak/data/streak_api.dart';
import 'notification_service.dart';
import 'reminder_times.dart';

Future<void>? _inflight;
DateTime? _lastSync;

/// [force] bypasses the short quiet period used for resume. Overlapping calls share one fetch.
Future<void> syncReminders(WidgetRef ref, {bool force = false}) async {
  if (shouldSkipReminderSync(lastSync: _lastSync, now: DateTime.now(), force: force)) return;
  final current = _inflight;
  if (current != null) {
    await current;
    if (!force) return;
  }
  final run = _sync(ref);
  _inflight = run;
  try {
    await run;
    _lastSync = DateTime.now();
  } finally {
    if (identical(_inflight, run)) _inflight = null;
  }
}

Future<void> _sync(WidgetRef ref) async {
  final service = NotificationService.instance;
  await service.init();
  try {
    final streak = await ref.read(streakApiProvider).current();
    final expenses = await ref.read(fixedExpenseApiProvider).list();
    final now = DateTime.now();
    final upcoming = occurrencesInRange(expenses.items, now, now.add(const Duration(days: 40)));
    final planned = <PlannedReminder>[];
    for (var index = 0; index < upcoming.length && index < fixedNotificationWindow; index++) {
      final occurrence = upcoming[index];
      final when = DateTime(
        occurrence.date.year,
        occurrence.date.month,
        occurrence.date.day,
        fixedExpenseHour,
      );
      final amount = occurrence.item.amount.format();
      final income = occurrence.item.isIncome;
      planned.add(
        PlannedReminder(
          id: fixedNotificationIdStart + index,
          when: when,
          title: income ? '${occurrence.item.name} yattı' : '${occurrence.item.name} gerçekleşti',
          body: '${income ? '+' : '−'}$amount • Düzenli işlem',
          payload: 'fixed',
        ),
      );
    }
    await service.apply(
      streakPlan: planStreakReminder(checkedInToday: streak.checkedInToday, currentStreak: streak.currentStreak),
      fixed: planned,
    );
  } catch (_) {
    // Notifications stay optional when the network or permission call fails.
  }
}
