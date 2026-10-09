import '../../../core/utils/dates.dart';

class StreakSnapshot {
  const StreakSnapshot({
    required this.currentStreak,
    required this.longestStreak,
    required this.completedCycles,
    required this.lastCheckinDate,
    required this.maxDays,
    required this.checkedInToday,
    required this.coins,
    required this.awarded,
    required this.bonus,
    required this.alreadyCheckedIn,
  });

  final int currentStreak;
  final int longestStreak;
  final int completedCycles;
  final DateTime? lastCheckinDate;
  final int maxDays;
  final bool checkedInToday;
  final int coins;
  final int awarded;
  final int bonus;
  final bool alreadyCheckedIn;

  /// Visual stage of the default flame: 1–6, 7–13, 14–21.
  int get stage {
    if (currentStreak >= 14) return 3;
    if (currentStreak >= 7) return 2;
    if (currentStreak >= 1) return 1;
    return 0;
  }

  bool get celebrates => awarded > 0 && (currentStreak == 7 || currentStreak == 14 || currentStreak == 21);

  factory StreakSnapshot.fromJson(Map<String, dynamic> json) => StreakSnapshot(
        currentStreak: json['current_streak'] as int,
        longestStreak: json['longest_streak'] as int,
        completedCycles: json['completed_cycles'] as int,
        lastCheckinDate: json['last_checkin_date'] == null ? null : parseIsoDate(json['last_checkin_date'] as String),
        maxDays: json['max_days'] as int,
        checkedInToday: json['checked_in_today'] as bool,
        coins: json['coins'] as int,
        awarded: json['awarded'] as int? ?? 0,
        bonus: json['bonus'] as int? ?? 0,
        alreadyCheckedIn: json['already_checked_in'] as bool? ?? false,
      );
}

class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.delta,
    required this.reason,
    required this.balanceAfter,
    required this.createdAt,
  });

  final String id;
  final int delta;
  final String reason;
  final int balanceAfter;
  final DateTime createdAt;

  factory LedgerEntry.fromJson(Map<String, dynamic> json) => LedgerEntry(
        id: json['id'] as String,
        delta: json['delta'] as int,
        reason: json['reason'] as String,
        balanceAfter: json['balance_after'] as int,
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      );
}

class LedgerPage {
  const LedgerPage({required this.items, required this.nextCursor});

  final List<LedgerEntry> items;
  final String? nextCursor;

  factory LedgerPage.fromJson(Map<String, dynamic> json) => LedgerPage(
        items: [
          for (final item in json['items'] as List) LedgerEntry.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
        nextCursor: json['next_cursor'] as String?,
      );
}

String ledgerReasonLabel(String reason) => switch (reason) {
      'streak_daily' => 'Günlük seri',
      'streak_bonus' => 'Seri bonusu',
      'achievement' => 'Başarım',
      'market_purchase' => 'Pazar',
      'milestone_unlock' => 'Milestone',
      'admin' => 'Düzeltme',
      _ => reason,
    };
