import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/card_heading.dart';
import '../../../core/widgets/depth_button.dart';
import '../../transactions/data/category_style.dart';
import '../../transactions/data/transaction_api.dart';
import '../../transactions/data/transaction_models.dart';
import '../../progress/data/progress_api.dart';
import '../../progress/presentation/advice_screen.dart';
import '../data/daily_series.dart';

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key});

  @override
  ConsumerState<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<HomeTab> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  TransactionPage? _monthPage;
  TransactionPage? _recent;
  List<DayTotal>? _week;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  bool get _canGoForward {
    final now = DateTime.now();
    return _month.year < now.year || (_month.year == now.year && _month.month < now.month);
  }

  bool get _canGoBack => _month.year > 2000 || _month.month > 1;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(transactionApiProvider);
      final today = dateOnly(DateTime.now());
      final start = DateTime(_month.year, _month.month);
      final endOfMonth = DateTime(_month.year, _month.month + 1, 0);
      final end = endOfMonth.isAfter(today) ? today : endOfMonth;
      final weekStart = today.subtract(const Duration(days: 6));
      final results = await Future.wait([
        api.list(from: start, to: end, limit: 1),
        api.list(limit: 5),
        api.list(from: weekStart, to: today, limit: 100),
      ]);
      if (!mounted) return;
      setState(() {
        _monthPage = results[0];
        _recent = results[1];
        _week = buildDailySeries(results[2].items, weekStart, today);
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

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(txRevisionProvider, (previous, next) {
      if (previous != null && previous != next) {
        _load();
        notifyProgressChanged(ref);
      }
    });

    if (_loading && _monthPage == null) return const AppLoading();
    if (_error != null && _monthPage == null) {
      return AppErrorView(message: _error!, onRetry: _load);
    }

    final colors = context.colors;
    final month = _monthPage!;
    final recent = _recent?.items ?? const <TransactionItem>[];
    final week = _week ?? const <DayTotal>[];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 128),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Önceki ay',
                onPressed: _canGoBack ? () => _shiftMonth(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  formatMonthTr(_month),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Sonraki ay',
                onPressed: _canGoForward ? () => _shiftMonth(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _SummaryCard(
            monthLabel: formatMonthTr(_month),
            income: month.income,
            expense: month.expense,
            net: month.net,
          ),
          const SizedBox(height: 16),
          const AdvicePreview(),
          const SizedBox(height: 16),
          _WeekChart(days: week),
          const SizedBox(height: 16),
          Text('Kısayollar', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          const _Shortcuts(),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Text('Son işlemler', style: Theme.of(context).textTheme.titleMedium)),
              TextButton(
                onPressed: () => context.push('/history'),
                child: const Text('Tümünü gör'),
              ),
            ],
          ),
          if (recent.isEmpty)
            const AppEmpty(icon: Icons.receipt_long_outlined, message: 'Henüz işlem yok.')
          else
            for (final item in recent) _TransactionTile(item: item),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: colors.expense)),
          ],
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.monthLabel,
    required this.income,
    required this.expense,
    required this.net,
  });

  final String monthLabel;
  final Money income;
  final Money expense;
  final Money net;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CardHeading(icon: Icons.bar_chart_rounded, title: 'Aylık özet', subtitle: monthLabel),
            const SizedBox(height: 18),
            Row(
              children: [
                _Amount(label: 'Gelir', value: income, tone: colors.income),
                _StatDivider(color: colors.surfaceAlt),
                _Amount(label: 'Gider', value: expense, tone: colors.expense),
                _StatDivider(color: colors.surfaceAlt),
                _Amount(
                  label: 'Net',
                  value: net,
                  tone: net.kurus >= 0 ? colors.income : colors.expense,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 36, margin: const EdgeInsets.symmetric(horizontal: 10), color: color);
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.label, required this.value, required this.tone});

  final String label;
  final Money value;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: context.colors.textMuted, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value.format(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: tone, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.days});

  final List<DayTotal> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasData = days.any((day) => !day.isEmpty);
    var maxKurus = 0;
    for (final day in days) {
      if (day.income.kurus > maxKurus) maxKurus = day.income.kurus;
      if (day.expense.kurus > maxKurus) maxKurus = day.expense.kurus;
    }
    final maxY = maxKurus == 0 ? 1.0 : maxKurus / 100 * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CardHeading(icon: Icons.stacked_line_chart, title: 'Son 7 gün', subtitle: 'Gelir ve gider'),
            const SizedBox(height: 16),
            if (!hasData)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  'Son 7 günde işlem yok.',
                  style: TextStyle(color: colors.textMuted),
                ),
              )
            else
              SizedBox(
                height: 160,
                child: BarChart(
                  BarChartData(
                    maxY: maxY,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(enabled: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          getTitlesWidget: (value, meta) {
                            final index = value.toInt();
                            if (index < 0 || index >= days.length) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                formatWeekdayTr(days[index].day),
                                style: TextStyle(color: colors.textMuted, fontSize: 11),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < days.length; i++)
                        BarChartGroupData(
                          x: i,
                          barsSpace: 3,
                          barRods: [
                            BarChartRodData(
                              toY: days[i].income.kurus / 100,
                              color: colors.income,
                              width: 6,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            BarChartRodData(
                              toY: days[i].expense.kurus / 100,
                              color: colors.expense,
                              width: 6,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                _LegendDot(color: colors.income, label: 'Gelir'),
                const SizedBox(width: 16),
                _LegendDot(color: colors.expense, label: 'Gider'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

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

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DepthButton(
          icon: Icons.history,
          label: 'Geçmiş',
          expand: true,
          onPressed: () => context.push('/history'),
        ),
        const SizedBox(height: 10),
        DepthButton(
          icon: Icons.event_repeat_outlined,
          label: 'Sabit Giderler',
          expand: true,
          onPressed: () => context.push('/fixed-expenses'),
        ),
        const SizedBox(height: 10),
        DepthButton(
          icon: Icons.local_fire_department_outlined,
          label: 'Alışkanlıklar',
          expand: true,
          onPressed: () => context.push('/habits'),
        ),
        const SizedBox(height: 10),
        DepthButton(
          icon: Icons.flag_outlined,
          label: "Milestone'lar",
          expand: true,
          onPressed: () => context.push('/milestones'),
        ),
        const SizedBox(height: 10),
        DepthButton(
          icon: Icons.bolt_outlined,
          label: 'Streak',
          expand: true,
          onPressed: () => context.push('/streak'),
        ),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.item});

  final TransactionItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = item.isIncome ? colors.income : colors.expense;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => context.push('/transactions/${item.id}', extra: item),
        leading: CircleAvatar(
          backgroundColor: colors.surfaceAlt,
          child: Icon(categoryIcon(item.category.icon), color: item.category.color),
        ),
        title: Text(item.category.name),
        subtitle: Text(
          item.note == null ? formatDateTr(item.occurredOn) : '${formatDateTr(item.occurredOn)} · ${item.note}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          '${item.isIncome ? '+' : '−'}${item.amount.format()}',
          style: TextStyle(color: tone, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
