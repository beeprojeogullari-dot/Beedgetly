import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/card_heading.dart';
import '../../../core/widgets/glow_card.dart';
import '../data/report_models.dart';

const _chartDuration = Duration(milliseconds: 400);

class ChartCard extends StatelessWidget {
  const ChartCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardHeading(icon: Icons.pie_chart_outline, title: title),
          const SizedBox(height: 16),
          child,
        ],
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

class IncomeExpenseChart extends StatefulWidget {
  const IncomeExpenseChart({super.key, required this.series});

  final List<ReportBucket> series;

  @override
  State<IncomeExpenseChart> createState() => _IncomeExpenseChartState();
}

class _IncomeExpenseChartState extends State<IncomeExpenseChart> {
  var _bars = true;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final series = widget.series;
    final hasData = series.any((bucket) => bucket.income.kurus > 0 || bucket.expense.kurus > 0);
    if (!hasData) return const ChartEmpty(message: 'Bu dönemde işlem yok.');

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StyleChoice(
                icon: Icons.bar_chart_rounded,
                label: 'Çubuk',
                selected: _bars,
                onTap: () => setState(() => _bars = true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StyleChoice(
                icon: Icons.show_chart_rounded,
                label: 'Çizgi',
                selected: !_bars,
                onTap: () => setState(() => _bars = false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_bars) _Bars(series: series) else _RunningLine(series: series),
        const SizedBox(height: 8),
        if (_bars)
          Row(
            children: [
              ChartLegend(color: colors.income, label: 'Gelir'),
              const SizedBox(width: 16),
              ChartLegend(color: colors.expense, label: 'Gider'),
            ],
          )
        else
          ChartLegend(color: colors.primary, label: 'Net Bakiye'),
      ],
    );
  }
}

class _StyleChoice extends StatelessWidget {
  const _StyleChoice({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = selected ? colors.onPrimary : colors.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? colors.primary : colors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(color: foreground, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.series});

  final List<ReportBucket> series;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    var maxKurus = 0;
    for (final bucket in series) {
      if (bucket.income.kurus > maxKurus) maxKurus = bucket.income.kurus;
      if (bucket.expense.kurus > maxKurus) maxKurus = bucket.expense.kurus;
    }
    final crowded = series.length > 16;
    final rodWidth = crowded ? 3.0 : 7.0;

    return SizedBox(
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
    );
  }
}

BarChartRodData _rod(Money amount, Color color, double width) {
  return BarChartRodData(
    toY: amount.kurus / 100,
    color: color,
    width: width,
    borderRadius: BorderRadius.circular(4),
  );
}

/// One line for the period: income raises the running total, expense lowers it.
class _RunningLine extends StatelessWidget {
  const _RunningLine({required this.series});

  final List<ReportBucket> series;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final points = _runningKurus(series);
    var minKurus = 0;
    var maxKurus = 0;
    for (final point in points) {
      if (point < minKurus) minKurus = point;
      if (point > maxKurus) maxKurus = point;
    }
    final span = maxKurus - minKurus;
    final pad = span == 0 ? 100 : (span * 0.15).round();

    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: series.length.toDouble(),
          minY: (minKurus - pad) / 100,
          maxY: (maxKurus + pad) / 100,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              HorizontalLine(y: 0, color: colors.textMuted.withValues(alpha: 0.35), strokeWidth: 1),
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
                    _runningTip(series, points, spot.x.toInt()),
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
                interval: 1,
                reservedSize: 28,
                getTitlesWidget: (value, meta) => _runningLabel(value, series, colors.textMuted),
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i] / 100),
              ],
              isCurved: series.length > 2,
              preventCurveOverShooting: true,
              color: colors.primary,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(show: series.length <= 16),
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
}

/// Starts at zero, then one point per bucket after that bucket's income and expense.
List<int> _runningKurus(List<ReportBucket> series) {
  final points = <int>[0];
  var total = 0;
  for (final bucket in series) {
    total += bucket.income.kurus - bucket.expense.kurus;
    points.add(total);
  }
  return points;
}

String _runningTip(List<ReportBucket> series, List<int> points, int index) {
  final net = Money.fromKurus(points[index]);
  if (index == 0) return 'Başlangıç\n${net.format()}';
  return '${series[index - 1].label}\n${net.format()}';
}

Widget _runningLabel(double value, List<ReportBucket> series, Color color) {
  final index = value.round();
  if ((value - index).abs() > 0.01 || index <= 0 || index > series.length) {
    return const SizedBox.shrink();
  }
  final bucketIndex = index - 1;
  if (!_showLabel(bucketIndex, series.length)) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(series[bucketIndex].label, style: TextStyle(color: color, fontSize: 10)),
  );
}

/// Income slices stay in the green family, expense slices in the red family.
/// Stored category colors are not used here, so a gold category cannot paint the chart yellow.
Color categorySliceColor(Color base, int index, int count) {
  if (count <= 1) return base;
  final light = Color.lerp(base, Colors.white, 0.45)!;
  return Color.lerp(base, light, index / (count - 1))!;
}

class CategoryDonut extends StatelessWidget {
  const CategoryDonut({
    super.key,
    required this.kind,
    required this.slices,
    required this.selected,
    required this.emptyMessage,
    required this.onSelect,
  });

  final String kind;
  final List<CategorySlice> slices;
  final int selected;
  final String emptyMessage;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return ChartEmpty(message: emptyMessage);
    final colors = context.colors;
    final base = kind == 'income' ? colors.income : colors.expense;
    final index = selected.clamp(0, slices.length - 1);
    final current = slices[index];
    Color toneAt(int i) => categorySliceColor(base, i, slices.length);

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
                              color: toneAt(i),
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
            color: toneAt(i),
            selected: i == index,
            onTap: () => onSelect(i),
          ),
      ],
    );
  }
}

class _SliceRow extends StatelessWidget {
  const _SliceRow({required this.slice, required this.color, required this.selected, required this.onTap});

  final CategorySlice slice;
  final Color color;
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
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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
      return const ChartEmpty(message: 'Net Bakiye için işlem yok.');
    }
    final hasData = series.any((bucket) => bucket.income.kurus > 0 || bucket.expense.kurus > 0);
    if (!hasData) return const ChartEmpty(message: 'Net Bakiye için işlem yok.');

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
