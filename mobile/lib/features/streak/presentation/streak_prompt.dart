import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/data/session_controller.dart';
import '../../market/data/market_api.dart';
import '../../market/presentation/market_style.dart';
import '../../progress/data/progress_api.dart';
import '../data/streak_api.dart';

final _celebratedDays = <String>{};

const _dayMessages = [
  'Çoğu kişi burada bırakmıştı. Sen bırakmadın.',
  'Harikasın. Böyle devam et.',
  'Bugün de geldin. Bu, küçük bir zafer.',
  'Zor olan sürdürmek. Sen sürdürüyorsun.',
  'Bir gün daha. Alışkanlık böyle kurulur.',
];

/// Records today's check-in once the signed-in shell is open. Same-day repeats change nothing.
Future<void> recordDailyCheckIn(BuildContext context, WidgetRef ref) async {
  if (ref.read(sessionProvider).me == null) return;
  try {
    final result = await ref.read(streakApiProvider).checkIn();
    ref.read(sessionProvider).setCoins(result.coins);
    notifyProgressChanged(ref);
    if (!context.mounted || result.awarded <= 0) return;
    final day = result.lastCheckinDate;
    final key = day == null ? '' : '${day.year}-${day.month}-${day.day}';
    if (!_celebratedDays.add(key)) return;
    final iconKey = ref.read(inventoryProvider).asData?.value.streakIcon?.assetKey ?? 'streak_flame';
    final index = result.currentStreak <= 0 ? 0 : (result.currentStreak - 1) % _dayMessages.length;
    await showDialog<void>(
      context: context,
      builder: (context) => _DayGreeting(
        days: result.currentStreak,
        iconKey: iconKey,
        stage: result.stage,
        message: _dayMessages[index],
      ),
    );
  } on ApiException {
    // The streak screen retries and shows the error.
  }
}

class _DayGreeting extends StatelessWidget {
  const _DayGreeting({
    required this.days,
    required this.iconKey,
    required this.stage,
    required this.message,
  });

  final int days;
  final String iconKey;
  final int stage;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AlertDialog(
      backgroundColor: colors.surface,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(marketIcon(iconKey, stage: stage), color: colors.primary, size: 48),
          const SizedBox(height: 12),
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: colors.primary, shape: BoxShape.circle),
            child: Text(
              '$days',
              style: TextStyle(color: colors.onPrimary, fontSize: 28, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textPrimary, height: 1.35),
          ),
        ],
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam')),
      ],
    );
  }
}
