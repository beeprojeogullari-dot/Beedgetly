import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/card_heading.dart';
import '../data/report_models.dart';

const _chartDuration = Duration(milliseconds: 400);

class ChartCard extends StatelessWidget {
  const ChartCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CardHeading(icon: Icons.pie_chart_outline, title: title),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class ChartEmpty extends StatelessWidget {
  const ChartEmpty({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.textMuted),
        ),
      ),
    );
  }
}

class IncomeExpenseChart extends StatelessWidget {
  const IncomeExpenseChart({super.key, required this.series});

  final List<ReportBucket> series;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasData = series.any((bucket) => bucket.income.kurus > 0 || bucket.expense.kurus > 0);
    if (!hasData) return const ChartEmpty(message: 'Bu dönemde işlem yok.');

    var maxKurus = 0;
    for (final bucket in series) {
      if (bucket.income.kurus > maxKurus) maxKurus = bucket.income.kurus;
      if (bucket.expense.kurus > maxKurus) maxKurus = bucket.expense.kurus;
    }
    final crowded = series.length > 16;
    final rodWidth = crowded ? 3.0 : 7.0;

    return Column(
      children: [
        SizedBox(
          height: 180,
          child: BarChart(
            BarChartData(
              maxY: maxKurus / 100 * 1.2,
              alignment: BarChartAlignment.spaceAround,
              groupsSpace: crowded ? 2 : 8,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  tooltipBorderRadius: BorderRadius.circular(12),
                  tooltipBorder: BorderSide(color: colors.border),
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  maxContentWidth: 160,
                  getTooltipColor: (group) => colors.surfaceAlt,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final bucket = series[group.x];
                    final amount = rodIndex == 0 ? bucket.income : bucket.expense;
                    final name = rodIndex == 0 ? 'Gelir' : 'Gider';
                    return BarTooltipItem(
                      '$name\n${amount.format()}',
                      TextStyle(color: colors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) => _bucketLabel(value, series, colors.textMuted),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < series.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: crowded ? 1 : 3,
                    barRods: [
                      _rod(series[i].income, colors.income, rodWidth),
                      _rod(series[i].expense, colors.expense, rodWidth),
                    ],
                  ),
              ],
            ),
            duration: _chartDuration,
            curve: Curves.easeOutCubic,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            ChartLegend(color: colors.income, label: 'Gelir'),
            const SizedBox(width: 16),
            ChartLegend(color: colors.expense, label: 'Gider'),
          ],
        ),
      ],
    );
  }

  BarChartRodData _rod(Money amount, Color color, double width) {
    return BarChartRodData(
      toY: amount.kurus / 100,
      color: color,
      width: width,
      borderRadius: BorderRadius.circular(4),
    );
  }
}

class CategoryDonut extends StatelessWidget {
  const CategoryDonut({
    super.key,
    required this.slices,
    required this.selected,
    required this.emptyMessage,
    required this.onSelect,
  });

  final List<CategorySlice> slices;
  final int selected;
  final String emptyMessage;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return ChartEmpty(message: emptyMessage);
    final colors = context.colors;
    final index = selected.clamp(0, slices.length - 1);
    final current = slices[index];

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final side = math.min(constraints.maxWidth, 200).toDouble();
            final outer = side / 2 - 1;
            final selectedRadius = outer * 0.34;
            final centerRadius = outer - selectedRadius;
            return Center(
              child: SizedBox(
                width: side,
                height: side,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        centerSpaceRadius: centerRadius,
                        sectionsSpace: 2,
                        startDegreeOffset: -90,
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            if (event is! FlTapUpEvent) return;
                            final touched = response?.touchedSection?.touchedSectionIndex ?? -1;
                            if (touched >= 0) onSelect(touched);
                          },
                        ),
                        sections: [
                          for (var i = 0; i < slices.length; i++)
                            PieChartSectionData(
                              value: slices[i].amount.kurus.toDouble(),
                              color: slices[i].color,
                              radius: i == index ? selectedRadius : selectedRadius * 0.86,
                              showTitle: false,
                              borderSide: BorderSide(color: colors.background, width: 2),
                            ),
                        ],
                      ),
                      duration: _chartDuration,
                      curve: Curves.easeOutCubic,
                    ),
                    SizedBox(
                      width: centerRadius * 1.7,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatShare(current.share),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            current.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: colors.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Semantics(
          label: '${current.name}, ${current.amount.format()}, ${formatShare(current.share)}',
          child: Text(
            '${current.name} · ${current.amount.format()} · ${formatShare(current.share)}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < slices.length; i++)
          _SliceRow(
            slice: slices[i],
            selected: i == index,
            onTap: () => onSelect(i),
          ),
      ],
    );
  }
}

class _SliceRow extends StatelessWidget {
  const _SliceRow({required this.slice, required this.selected, required this.onTap});

  final CategorySlice slice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? colors.surfaceAlt : colors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: slice.color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(slice.name)),
                  Text(formatShare(slice.share), style: TextStyle(color: colors.textMuted)),
                  const SizedBox(width: 8),
                  Text(slice.amount.format(), style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NetLineChart extends StatelessWidget {
  const NetLineChart({super.key, required this.series, required this.netSeries});

  final List<ReportBucket> series;
  final List<Money> netSeries;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (series.isEmpty || netSeries.length != series.length) {
      return const ChartEmpty(message: 'Net bakiye için işlem yok.');
    }
    final hasData = series.any((bucket) => bucket.income.kurus > 0 || bucket.expense.kurus > 0);
    if (!hasData) return const ChartEmpty(message: 'Net bakiye için işlem yok.');

    final bounds = _bounds(netSeries);
    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (series.length - 1).toDouble(),
          minY: bounds.$1,
          maxY: bounds.$2,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(color: colors.border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              HorizontalLine(y: 0, color: colors.textMuted.withValues(alpha: 0.45), strokeWidth: 1),
            ],
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              tooltipBorderRadius: BorderRadius.circular(12),
              tooltipBorder: BorderSide(color: colors.border),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (spot) => colors.surfaceAlt,
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  LineTooltipItem(
                    '${series[spot.x.toInt()].label}\n${netSeries[spot.x.toInt()].format()}',
                    TextStyle(color: colors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) => _bucketLabel(value, series, colors.textMuted),
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < netSeries.length; i++) FlSpot(i.toDouble(), netSeries[i].kurus / 100),
              ],
              isCurved: series.length > 2,
              preventCurveOverShooting: true,
              color: colors.primary,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(show: series.length <= 12),
              belowBarData: BarAreaData(
                show: true,
                color: colors.primary.withValues(alpha: 0.16),
                cutOffY: 0,
                applyCutOffY: true,
              ),
            ),
          ],
        ),
        duration: _chartDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  (double, double) _bounds(List<Money> points) {
    var minKurus = 0;
    var maxKurus = 0;
    for (final point in points) {
      if (point.kurus < minKurus) minKurus = point.kurus;
      if (point.kurus > maxKurus) maxKurus = point.kurus;
    }
    final minY = minKurus / 100;
    final maxY = maxKurus / 100;
    final span = maxY - minY;
    final pad = span == 0 ? 1.0 : span * 0.15;
    return (minY - pad, maxY + pad);
  }
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: context.colors.textMuted, fontSize: 12)),
      ],
    );
  }
}

Widget _bucketLabel(double value, List<ReportBucket> series, Color color) {
  final index = value.toInt();
  if (index < 0 || index >= series.length || value != index.toDouble()) {
    return const SizedBox.shrink();
  }
  if (!_showLabel(index, series.length)) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(series[index].label, style: TextStyle(color: color, fontSize: 10)),
  );
}

bool _showLabel(int index, int length) {
  if (length <= 12) return true;
  final day = index + 1;
  final isTick = day == 1 || day % 5 == 0;
  if (isTick) return true;
  if (index != length - 1) return false;
  final previousDay = day - 1;
  return previousDay != 1 && previousDay % 5 != 0;
}
