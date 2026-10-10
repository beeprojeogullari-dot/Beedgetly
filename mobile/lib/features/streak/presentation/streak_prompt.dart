import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../auth/data/session_controller.dart';
import '../../progress/data/progress_api.dart';
import '../data/streak_api.dart';

final _celebratedDays = <String>{};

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
    final name = AppStrings.currencyName;
    if (result.celebrates) {
      final colors = context.colors;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(Icons.local_fire_department, color: colors.primary, size: 48),
          title: const Text('Seri büyüdü'),
          content: Text('${result.currentStreak}. gün. +${result.awarded} $name kazandın.'),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam')),
          ],
        ),
      );
    } else {
      showMessage(context, 'Bugünkü giriş kaydedildi. +${result.awarded} $name');
    }
  } on ApiException {
    // The streak screen retries and shows the error.
  }
}
