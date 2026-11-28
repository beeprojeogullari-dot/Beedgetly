import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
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
  String _iconKey = 'streak_flame';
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
      final streak = await ref.read(streakApiProvider).checkIn();
      var iconKey = _iconKey;
      try {
        iconKey = (await ref.read(marketApiProvider).inventory()).streakIcon?.assetKey ?? iconKey;
      } catch (_) {}
      if (!mounted) return;
      ref.read(sessionProvider).setCoins(streak.coins);
      setState(() {
        _streak = streak;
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

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Seri',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
        ),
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
              : LayoutBuilder(
                  builder: (context, constraints) => RefreshIndicator(
                    onRefresh: _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: SizedBox(
                        height: constraints.maxHeight,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: Column(
                            children: [
                              _Hero(streak: _streak!, assetKey: _iconKey),
                              const SizedBox(height: 16),
                              Expanded(child: _Cycle(streak: _streak!)),
                              const SizedBox(height: 8),
                              Text(
                                'En uzun seri ${_streak!.longestStreak} gün · Tamamlanan döngü ${_streak!.completedCycles}',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: colors.textMuted),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(_error!, style: TextStyle(color: colors.expense)),
                              ],
                              TextButton(
                                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                                onPressed: () => context.push('/coins'),
                                child: Text('${AppStrings.currencyTitle} hareketleri'),
                              ),
                              Text(
                                'Alışkanlık edinmek yaklaşık 21 gün sürer.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: colors.textMuted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        const columns = 4;
        const gap = 10.0;
        final rows = (streak.maxDays / columns).ceil();
        final cellW = (constraints.maxWidth - gap * (columns - 1)) / columns;
        final cellH = rows == 0 ? cellW : (constraints.maxHeight - gap * (rows - 1)) / rows;
        final size = math.min(cellW, math.max(cellH, 0));
        return Center(
          child: SizedBox(
            width: size * columns + gap * (columns - 1),
            height: size * rows + gap * (rows - 1),
            child: GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: gap,
              crossAxisSpacing: gap,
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
                          fontSize: size < 36 ? 11 : size * 0.32,
                          fontWeight: FontWeight.w600,
                          color: day <= streak.currentStreak ? colors.onPrimary : colors.textMuted,
                        ),
                      ),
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
