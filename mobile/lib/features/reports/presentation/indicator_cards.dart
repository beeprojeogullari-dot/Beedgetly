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
    final showChange = data != null || !loading;
    final cards = [
      _MiniCard(
        title: 'Dolar',
        subtitle: data == null ? null : formatDateTr(data.fxDate),
        value: data == null ? placeholder : '${_fxFormat.format(data.usd)} ₺',
        change: showChange ? _Change(data?.usdChange, risingIsGood: true) : null,
      ),
      _MiniCard(
        title: 'Euro',
        subtitle: data == null ? null : formatDateTr(data.fxDate),
        value: data == null ? placeholder : '${_fxFormat.format(data.eur)} ₺',
        change: showChange ? _Change(data?.eurChange, risingIsGood: true) : null,
      ),
      _MiniCard(
        title: 'Enflasyon',
        subtitle: data == null ? 'Geçen ay' : formatMonthTr(data.inflationMonth),
        value: data == null ? placeholder : '%${_percentFormat.format(data.inflationPercent)}',
        change: showChange ? _Change(data?.inflationChange, risingIsGood: false) : null,
      ),
      _MiniCard(
        title: 'Faiz',
        subtitle: data == null ? 'Geçen ay' : formatMonthTr(data.rateDate),
        value: data == null ? placeholder : '%${_percentFormat.format(data.policyRate)}',
        change: showChange ? _Change(data?.rateChange, risingIsGood: false) : null,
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
  const _MiniCard({required this.title, required this.value, this.subtitle, this.change});

  final String title;
  final String value;
  final String? subtitle;
  final _Change? change;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GlowCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                ?change,
              ],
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

/// Monthly change badge. Zero or unknown shows a yellow dash.
class _Change extends StatelessWidget {
  const _Change(this.percent, {required this.risingIsGood});

  final double? percent;
  final bool risingIsGood;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final value = percent;
    if (value == null) {
      return Semantics(
        container: true,
        label: 'Aylık değişim yok',
        excludeSemantics: true,
        child: Text(
          '—',
          style: TextStyle(color: colors.warning, fontSize: 13, fontWeight: FontWeight.w700),
        ),
      );
    }
    if (value.abs() < 0.005) {
      return Semantics(
        container: true,
        label: 'Aylık değişim yüzde sıfır',
        excludeSemantics: true,
        child: Text(
          '%0,00',
          style: TextStyle(color: colors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
        ),
      );
    }
    final rising = value > 0;
    final color = rising == risingIsGood ? colors.income : colors.expense;
    final text = '%${_percentFormat.format(value.abs())}';
    return Semantics(
      container: true,
      label: 'Aylık ${rising ? 'artış' : 'düşüş'} $text',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(rising ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 13, color: color),
          const SizedBox(width: 2),
          Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
