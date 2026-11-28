import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../auth/data/session_controller.dart';
import '../../market/presentation/market_style.dart';
import '../data/progress_api.dart';

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final achievements = ref.watch(achievementsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Başarımlarım')),
      body: achievements.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorView(
          message: ApiException.from(error).message,
          onRetry: () => ref.invalidate(achievementsProvider),
        ),
        data: (list) {
          final colors = context.colors;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            itemCount: list.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = list.items[index];
              return Card(
                child: ListTile(
                  leading: Icon(
                    item.badgeAssetKey == null ? Icons.emoji_events_outlined : marketIcon(item.badgeAssetKey!),
                    color: item.unlocked ? colors.primary : colors.textMuted,
                  ),
                  title: Text(item.name),
                  subtitle: Text(item.unlocked ? item.description : 'Henüz açılmadı. ${item.description}'),
                  trailing: Text(
                    item.unlocked ? '+${item.rewardCoins}' : '${item.rewardCoins}',
                    style: TextStyle(
                      color: item.unlocked ? colors.income : colors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class MilestoneScreen extends ConsumerWidget {
  const MilestoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final milestones = ref.watch(_milestonesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Aşamalar',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
      body: milestones.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorView(
          message: ApiException.from(error).message,
          onRetry: () => ref.invalidate(_milestonesProvider),
        ),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              'Adımlar sırayla açılır. Her adım daha kişisel notlar getirir.',
              style: TextStyle(color: context.colors.textMuted),
            ),
            const SizedBox(height: 12),
            for (final item in list.items) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${item.orderIndex}. ${item.name}', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text(item.description),
                      const SizedBox(height: 12),
                      if (item.unlocked)
                        Text('Açık', style: TextStyle(color: context.colors.income, fontWeight: FontWeight.w600))
                      else if (item.available)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton(
                            onPressed: () => _unlock(context, ref, item.id, item.priceCoins, item.name),
                            child: Text('${item.priceCoins} coin ile aç'),
                          ),
                        )
                      else
                        Text(
                          'Önce bir önceki adım açılmalı.',
                          style: TextStyle(color: context.colors.textMuted),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              'Bu içerik genel bilgilendirme amaçlıdır, yatırım tavsiyesi değildir.',
              style: TextStyle(color: context.colors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _unlock(BuildContext context, WidgetRef ref, String id, int price, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(name),
        content: Text('$price coin harcanacak. Onaylıyor musun?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Aç')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final result = await ref.read(progressApiProvider).unlock(id);
      ref.read(sessionProvider).setCoins(result.coins);
      notifyProgressChanged(ref);
      ref.invalidate(_milestonesProvider);
      if (context.mounted) showMessage(context, '$name açıldı.');
    } on ApiException catch (error) {
      if (!context.mounted) return;
      showMessage(
        context,
        error.code == 'insufficient_coins' ? 'Yeterli coin yok.' : error.message,
      );
    }
  }
}

final _milestonesProvider = FutureProvider((ref) => ref.watch(progressApiProvider).milestones());
