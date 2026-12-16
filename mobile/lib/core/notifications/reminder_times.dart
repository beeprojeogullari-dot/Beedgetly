const streakHour = 20;
const monthlyReportHour = 10;
const fixedExpenseHour = 9;

const reminderQuietPeriod = Duration(seconds: 45);

const streakNotificationId = 1001;
const monthlyReportNotificationId = 1002;
const fixedNotificationIdStart = 20000;
const fixedNotificationWindow = 60;

enum StreakReminderPlan { none, today, tomorrow }

/// A streak reminder only exists while a streak is alive.
/// Today is used when the user has not checked in yet; otherwise tomorrow.
StreakReminderPlan planStreakReminder({required bool checkedInToday, required int currentStreak}) {
  if (currentStreak < 1) return StreakReminderPlan.none;
  return checkedInToday ? StreakReminderPlan.tomorrow : StreakReminderPlan.today;
}

/// Resume skips a new sync inside the quiet period. A data change passes [force].
bool shouldSkipReminderSync({required DateTime? lastSync, required DateTime now, required bool force}) {
  if (force || lastSync == null) return false;
  return now.difference(lastSync) < reminderQuietPeriod;
}
