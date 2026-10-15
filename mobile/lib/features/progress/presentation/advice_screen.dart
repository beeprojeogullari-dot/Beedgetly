import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/card_heading.dart';
import '../data/progress_api.dart';
import '../data/progress_models.dart';

class AdviceScreen extends ConsumerWidget {
  const AdviceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advice = ref.watch(adviceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tavsiyeler')),
      body: advice.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorView(
          message: ApiException.from(error).message,
          onRetry: () => ref.invalidate(adviceProvider),
        ),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            for (final item in list.items) ...[
              item.locked ? _LockedAdviceCard(item: item) : _AdviceCard(item: item),
              const SizedBox(height: 12),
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

class AdvicePreview extends ConsumerWidget {
  const AdvicePreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advice = ref.watch(adviceProvider);
    final colors = context.colors;
    return advice.when(
      loading: () => const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (error, _) => Card(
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
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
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
    return Card(
      child: Padding(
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
    return Card(
      child: Padding(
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
      ),
    );
  }
}
