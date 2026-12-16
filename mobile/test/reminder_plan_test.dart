import 'package:beedgetly/core/notifications/reminder_times.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a live streak reminds today until the user checks in', () {
    expect(
      planStreakReminder(checkedInToday: false, currentStreak: 3),
      StreakReminderPlan.today,
    );
    expect(
      planStreakReminder(checkedInToday: true, currentStreak: 3),
      StreakReminderPlan.tomorrow,
    );
  });

  test('resume does not reschedule during the quiet period unless data changed', () {
    final now = DateTime(2026, 12, 16, 12);
    expect(
      shouldSkipReminderSync(lastSync: now.subtract(const Duration(seconds: 10)), now: now, force: false),
      isTrue,
    );
    expect(
      shouldSkipReminderSync(lastSync: now.subtract(const Duration(seconds: 10)), now: now, force: true),
      isFalse,
    );
    expect(
      shouldSkipReminderSync(lastSync: now.subtract(const Duration(seconds: 46)), now: now, force: false),
      isFalse,
    );
    expect(shouldSkipReminderSync(lastSync: null, now: now, force: false), isFalse);
  });

  test('there is no streak reminder before a streak exists', () {
    expect(
      planStreakReminder(checkedInToday: false, currentStreak: 0),
      StreakReminderPlan.none,
    );
    expect(
      planStreakReminder(checkedInToday: true, currentStreak: 0),
      StreakReminderPlan.none,
    );
  });
}
