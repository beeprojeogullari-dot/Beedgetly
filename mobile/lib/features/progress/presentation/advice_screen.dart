import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/card_heading.dart';
import '../../../core/widgets/glow_card.dart';
import '../../fixed_expenses/data/fixed_expense_api.dart';
import '../../fixed_expenses/domain/occurrences.dart';
import '../../profile/data/account_api.dart';
import '../data/progress_api.dart';
import '../data/progress_models.dart';
import '../domain/income_group.dart';

/// Coin ile açma duruyor; bu bayrak kartlarda kilit ve fiyat göstermez.
const kAdvicesFree = true;

final incomeGroupProvider = FutureProvider<IncomeGroupResult?>((ref) async {
  final profile = await ref.watch(accountApiProvider).profile();
  final expenses = await ref.watch(fixedExpenseApiProvider).list();
  final active = expenses.items.where((item) => item.isActive && !item.isIncome);
  final monthly = active.isEmpty
      ? null
      : active.fold<double>(0, (sum, item) => sum + monthlyEquivalentKurus(item)) / 100;
  return resolveIncomeGroup(netIncome: profile.monthlyIncome.kurus / 100, monthlyFixedExpenses: monthly);
});

class AdviceScreen extends ConsumerWidget {
  const AdviceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advice = ref.watch(adviceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tüm Tavsiyeler')),
      body: advice.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorView(
          message: ApiException.from(error).message,
          onRetry: () => ref.invalidate(adviceProvider),
        ),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const _IncomeGroupCard(),
            const SizedBox(height: 12),
            for (final item in list.items) ...[
              if (kAdvicesFree && item.locked)
                const SizedBox.shrink()
              else ...[
                item.locked ? _LockedAdviceCard(item: item) : _AdviceCard(item: item),
                const SizedBox(height: 12),
              ],
            ],
            Text(
              list.disclaimer,
              style: TextStyle(color: context.colors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _IncomeGroupCard extends ConsumerWidget {
  const _IncomeGroupCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final group = ref.watch(incomeGroupProvider);
    return group.when(
      loading: () => const GlowCard(child: SizedBox(height: 72, child: AppLoading(size: 72))),
      error: (error, _) => GlowCard(
        child: Text(ApiException.from(error).message, style: TextStyle(color: colors.textMuted)),
      ),
      data: (result) {
        if (result == null) {
          return GlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Gelir grubun', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                const Text('Gelir bilgini profilden ekle'),
              ],
            ),
          );
        }
        final rate = result.savingsRate;
        final percent = rate == null ? null : (rate * 100).round();
        return GlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(result.group.name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('SES ${result.group.ses}', style: TextStyle(color: colors.textMuted)),
              const SizedBox(height: 8),
              Text("Türkiye'de nüfusun yaklaşık %${result.group.populationPercent.toStringAsFixed(0)}'si bu grupta"),
              const SizedBox(height: 8),
              Text(
                result.isEstimated
                    ? 'Tahmini. Sabit giderlerini girdiğinde grubun kesinleşir.'
                    : 'Hesaplandı. Net tasarruf oranın: %$percent',
                style: TextStyle(color: result.isEstimated ? colors.warning : colors.income, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AdvicePreview extends ConsumerWidget {
  const AdvicePreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advice = ref.watch(adviceProvider);
    final colors = context.colors;
    return advice.when(
      loading: () => const GlowCard(
        child: SizedBox(
          height: 96,
          child: AppLoading(size: 96),
        ),
      ),
      error: (error, _) => GlowCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          title: Text(ApiException.from(error).message),
          trailing: IconButton(
            tooltip: 'Tekrar dene',
            onPressed: () => ref.invalidate(adviceProvider),
            icon: const Icon(Icons.refresh),
          ),
        ),
      ),
      data: (list) {
        final open = list.items.where((item) => !item.locked).firstOrNull;
        if (open == null) return const SizedBox.shrink();
        return GlowCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CardHeading(icon: Icons.lightbulb_outline, title: 'Günün tavsiyesi'),
                const SizedBox(height: 14),
                Text(open.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(open.body),
                const SizedBox(height: 10),
                Text(list.disclaimer, style: TextStyle(color: colors.textMuted, fontSize: 12)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => context.push('/advice'),
                    child: const Text('Tüm tavsiyeler'),
                  ),
                ),
              ],
            ),
        );
      },
    );
  }
}

class _AdviceCard extends StatelessWidget {
  const _AdviceCard({required this.item});

  final AdviceItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = switch (item.severity) {
      'warning' => colors.warning,
      'positive' => colors.income,
      _ => colors.primary,
    };
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.circle, size: 10, color: tone),
                const SizedBox(width: 8),
                Expanded(child: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600))),
              ],
            ),
            const SizedBox(height: 8),
            Text(item.body),
          ],
        ),
    );
  }
}

class _LockedAdviceCard extends StatelessWidget {
  const _LockedAdviceCard({required this.item});

  final AdviceItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lock_outline, color: colors.textMuted),
                const SizedBox(width: 8),
                Expanded(child: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600))),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              label: 'Kilitli önizleme',
              child: ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                    child: Text(
                      'Bu not, adım açılınca kendi rakamlarınla dolar.',
                      style: TextStyle(color: colors.textMuted),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
    );
  }
}
