import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../data/report_models.dart';
import 'report_charts.dart';
import 'report_choice.dart';

final _percentFormat = NumberFormat.decimalPatternDigits(locale: 'tr_TR', decimalDigits: 2);

const _shortMonths = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];

String _shortDate(DateTime date) => '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';

class InvestmentSimulation extends StatefulWidget {
  const InvestmentSimulation({
    super.key,
    required this.returns,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final InvestmentReturns? returns;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  State<InvestmentSimulation> createState() => _InvestmentSimulationState();
}

class _InvestmentSimulationState extends State<InvestmentSimulation> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final items = widget.returns?.items ?? const <InvestmentReturn>[];
    final index = items.isEmpty || _index < items.length ? _index : items.length - 1;
    final selected = items.isEmpty ? null : items[index];

    return ChartCard(
      title: 'Yatırım simülasyonu',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty && widget.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                widget.error ?? 'Karşılaştırma şu an yok.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textMuted),
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 8.0;
                final width = (constraints.maxWidth - gap * 2) / 3;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < items.length; i++)
                      SizedBox(
                        width: width,
                        child: ReportChoice(
                          label: items[i].name,
                          selected: i == index,
                          onTap: () => setState(() => _index = i),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            _ReturnCard(item: selected!),
            const SizedBox(height: 16),
            _HistoryChart(item: selected, loading: widget.loading, failed: widget.error != null, onRetry: widget.onRetry),
            const SizedBox(height: 8),
            Text(
              'Yatırım tavsiyesi değildir.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textMuted, fontSize: 12),
            ),
          ],
          if (widget.error != null && items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(widget.error!, textAlign: TextAlign.center, style: TextStyle(color: colors.textMuted)),
          ],
          if (widget.error != null)
            TextButton(onPressed: widget.onRetry, child: const Text('Tekrar dene')),
        ],
      ),
    );
  }
}

class _ReturnCard extends StatelessWidget {
  const _ReturnCard({required this.item});

  final InvestmentReturn item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final change = item.change;
    final start = item.startDate;
    final end = item.endDate;
    final rising = change != null && change > 0;
    final falling = change != null && change < 0;
    final color = change == null
        ? colors.textMuted
        : rising
            ? colors.income
            : falling
                ? colors.expense
                : colors.textMuted;
    final text = change == null ? '—' : '%${_percentFormat.format(change.abs())}';
    final dates = start != null && end != null ? '${_shortDate(start)} → ${_shortDate(end)}' : null;
    final label = change == null
        ? '${item.name} yıllık değişim bilinmiyor'
        : rising
            ? '${item.name} yıllık artış $text'
            : falling
                ? '${item.name} yıllık düşüş $text'
                : '${item.name} yıllık değişim $text';

    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (rising || falling)
                Icon(
                  rising ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                  color: color,
                  size: 28,
                ),
              if (rising || falling) const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  style: TextStyle(color: color, fontSize: 36, fontWeight: FontWeight.w700, height: 1),
                ),
              ),
            ],
          ),
          if (dates != null) ...[
            const SizedBox(height: 8),
            Text(dates, style: TextStyle(color: colors.textMuted, fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

class _HistoryChart extends StatelessWidget {
  const _HistoryChart({required this.item, required this.loading, required this.failed, required this.onRetry});

  final InvestmentReturn item;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final history = item.history;
    if (loading && history.isEmpty) {
      return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
    }
    if (history.length < 2) {
      return Column(
        children: [
          Text(
            failed ? 'Aylık veri alınamadı.' : 'Bu varlık için aylık veri yok.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted),
          ),
          if (failed) TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
        ],
      );
    }
    final spots = [for (var i = 0; i < history.length; i++) FlSpot(i.toDouble(), history[i].value)];
    final minY = spots.map((spot) => spot.y).reduce((a, b) => a < b ? a : b);
    final maxY = spots.map((spot) => spot.y).reduce((a, b) => a > b ? a : b);
    final pad = (maxY - minY).abs() < 0.01 ? (maxY == 0 ? 1.0 : maxY * 0.05) : (maxY - minY) * 0.12;
    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minY: minY - pad,
          maxY: maxY + pad,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (index < 0 || index >= history.length || index != value) return const SizedBox.shrink();
                  if (history.length > 6 && index.isOdd) return const SizedBox.shrink();
                  return Text(
                    _shortMonths[history[index].date.month - 1],
                    style: TextStyle(color: colors.textMuted, fontSize: 10),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (touched) => [
                for (final spot in touched)
                  LineTooltipItem(
                    '${_shortMonths[history[spot.x.round()].date.month - 1]}  ${NumberFormat.decimalPatternDigits(locale: 'tr_TR', decimalDigits: 2).format(spot.y)} ₺',
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: const Color(0xFFFFC513),
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: const Color(0x33FFC513)),
            ),
          ],
        ),
      ),
    );
  }
}
