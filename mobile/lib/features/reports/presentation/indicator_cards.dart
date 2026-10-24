import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/glow_card.dart';
import '../data/report_models.dart';

final _fxFormat = NumberFormat.decimalPatternDigits(locale: 'tr_TR', decimalDigits: 4);
final _percentFormat = NumberFormat.decimalPatternDigits(locale: 'tr_TR', decimalDigits: 2);

class IndicatorBoard extends StatelessWidget {
  const IndicatorBoard({
    super.key,
    required this.snapshot,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final MarketSnapshot? snapshot;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final data = snapshot;
    final placeholder = loading ? '…' : '—';
    final cards = [
      _MiniCard(
        title: 'Dolar',
        subtitle: data == null ? null : formatDateTr(data.fxDate),
        value: data == null ? placeholder : '${_fxFormat.format(data.usd)} ₺',
      ),
      _MiniCard(
        title: 'Euro',
        subtitle: data == null ? null : formatDateTr(data.fxDate),
        value: data == null ? placeholder : '${_fxFormat.format(data.eur)} ₺',
      ),
      _MiniCard(
        title: 'Enflasyon',
        subtitle: data == null ? 'Geçen ay' : formatMonthTr(data.inflationMonth),
        value: data == null ? placeholder : '%${_percentFormat.format(data.inflationPercent)}',
      ),
      _MiniCard(
        title: 'Faiz',
        subtitle: data == null ? 'Güncel' : formatDateTr(data.rateDate),
        value: data == null ? placeholder : '%${_percentFormat.format(data.policyRate)}',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 112,
          ),
          children: cards,
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          _IndicatorMessage(message: error!, onRetry: onRetry),
        ],
      ],
    );
  }
}

class _IndicatorMessage extends StatelessWidget {
  const _IndicatorMessage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        Text(message, textAlign: TextAlign.center, style: TextStyle(color: colors.textMuted)),
        TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
      ],
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.title, required this.value, this.subtitle});

  final String title;
  final String value;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GlowCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(color: colors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.textPrimary.withValues(alpha: 0.72), fontSize: 11),
              ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, height: 1),
              ),
            ),
          ],
        ),
    );
  }
}
