import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../reports/data/report_models.dart';
import '../../transactions/data/category_style.dart';
import '../data/habit_models.dart';

const _chartDuration = Duration(milliseconds: 400);

List<Color> habitPalette(AppColors colors) => [
      colors.primary,
      colors.expense,
      colors.warning,
      colors.income,
      colors.primaryDim,
      colors.textMuted,
    ];

class HabitCostChart extends StatelessWidget {
  const HabitCostChart({super.key, required this.series});

  final List<HabitBucket> series;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasData = series.any((bucket) => bucket.cost.kurus > 0);
    if (!hasData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: Text('Bu dönemde kayıt yok.')),
      );
    }
    var maxKurus = 0;
    for (final bucket in series) {
      if (bucket.cost.kurus > maxKurus) maxKurus = bucket.cost.kurus;
    }
    final crowded = series.length > 16;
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
              getTooltipColor: (group) => colors.surfaceAlt,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final bucket = series[group.x];
                return BarTooltipItem(
                  '${bucket.label}\n${bucket.cost.format()}',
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
                getTitlesWidget: (value, meta) {
                  if (!_showHabitLabel(value, series.length)) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(series[value.toInt()].label, style: TextStyle(color: colors.textMuted, fontSize: 10)),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < series.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: series[i].cost.kurus / 100,
                    color: colors.expense,
                    width: crowded ? 6 : 10,
                    borderRadius: BorderRadius.circular(4),
                  ),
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

class HabitDonut extends StatelessWidget {
  const HabitDonut({super.key, required this.slices});

  final List<HabitSlice> slices;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: Text('Dağılım için kayıt yok.')),
      );
    }
    final colors = context.colors;
    final palette = habitPalette(colors);
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final side = math.min(constraints.maxWidth, 200).toDouble();
            final outer = side / 2 - 1;
            final ring = outer * 0.34;
            return Center(
              child: SizedBox(
                width: side,
                height: side,
                child: PieChart(
                  PieChartData(
                    centerSpaceRadius: outer - ring,
                    sectionsSpace: 2,
                    startDegreeOffset: -90,
                    sections: [
                      for (var i = 0; i < slices.length; i++)
                        PieChartSectionData(
                          value: slices[i].cost.kurus.toDouble(),
                          color: palette[i % palette.length],
                          radius: ring,
                          showTitle: false,
                          borderSide: BorderSide(color: colors.background, width: 2),
                        ),
                    ],
                  ),
                  duration: _chartDuration,
                  curve: Curves.easeOutCubic,
                ),
              ),
            );
          },
        ),
        for (var i = 0; i < slices.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(categoryIcon(slices[i].icon), size: 18, color: palette[i % palette.length]),
                const SizedBox(width: 8),
                Expanded(child: Text(slices[i].name)),
                Text(formatShare(slices[i].share), style: TextStyle(color: colors.textMuted)),
                const SizedBox(width: 8),
                Text(slices[i].cost.format(), style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
      ],
    );
  }
}

class HabitQuantityChart extends StatelessWidget {
  const HabitQuantityChart({super.key, required this.series});

  final List<HabitBucket> series;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasData = series.any((bucket) => bucket.quantity > 0);
    if (!hasData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: Text('Miktar eğilimi için kayıt yok.')),
      );
    }
    var maxQty = 0.0;
    for (final bucket in series) {
      if (bucket.quantity > maxQty) maxQty = bucket.quantity;
    }
    return SizedBox(
      height: 160,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (series.length - 1).toDouble(),
          minY: 0,
          maxY: maxQty == 0 ? 1 : maxQty * 1.2,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(color: colors.border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  if (!_showHabitLabel(value, series.length)) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(series[value.toInt()].label, style: TextStyle(color: colors.textMuted, fontSize: 10)),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < series.length; i++) FlSpot(i.toDouble(), series[i].quantity),
              ],
              isCurved: series.length > 2,
              preventCurveOverShooting: true,
              color: colors.primary,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(show: series.length <= 12),
            ),
          ],
        ),
        duration: _chartDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

bool _showHabitLabel(double value, int length) {
  final index = value.toInt();
  if (index < 0 || index >= length || value != index.toDouble()) return false;
  if (length <= 12) return true;
  final day = index + 1;
  final isTick = day == 1 || day % 5 == 0;
  if (isTick) return true;
  if (index != length - 1) return false;
  final previous = day - 1;
  return previous != 1 && previous % 5 != 0;
}
