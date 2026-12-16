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
import '../../../core/widgets/auth_scaffold.dart';
import '../../../core/widgets/card_heading.dart';
import '../../../core/widgets/depth_button.dart';
import '../../../core/widgets/glow_card.dart';
import '../../transactions/data/category_style.dart';
import '../../transactions/data/transaction_api.dart';
import '../../transactions/data/transaction_models.dart';
import '../../progress/data/progress_api.dart';
import '../../progress/presentation/advice_screen.dart';
import '../data/daily_series.dart';

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key, this.onOpenReports});

  final VoidCallback? onOpenReports;

  @override
  ConsumerState<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<HomeTab> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  TransactionPage? _monthPage;
  DateTime? _loadedMonth;
  TransactionPage? _previousMonth;
  TransactionPage? _recent;
  List<DayTotal>? _week;
  String? _error;
  bool _loading = true;
  int _loadId = 0;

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
    final loadId = ++_loadId;
    final month = DateTime(_month.year, _month.month);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(transactionApiProvider);
      final today = dateOnly(DateTime.now());
      final start = month;
      final endOfMonth = DateTime(_month.year, _month.month + 1, 0);
      final end = endOfMonth.isAfter(today) ? today : endOfMonth;
      final weekStart = today.subtract(const Duration(days: 6));
      final previousStart = DateTime(_month.year, _month.month - 1);
      final previousEnd = DateTime(_month.year, _month.month, 0);
      final results = await Future.wait([
        api.list(from: start, to: end, limit: 1),
        api.list(limit: 5),
        api.list(from: weekStart, to: today, limit: 100),
        api.list(from: previousStart, to: previousEnd, limit: 1),
      ]);
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _monthPage = results[0];
        _loadedMonth = start;
        _recent = results[1];
        _week = buildDailySeries(results[2].items, weekStart, today);
        _previousMonth = results[3];
        _loading = false;
      });
    } catch (error) {
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _loading = true;
      _error = null;
    });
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

    final monthMatches = _loadedMonth != null && _loadedMonth!.year == _month.year && _loadedMonth!.month == _month.month;
    if (_loading && (_monthPage == null || !monthMatches)) return const AppLoading();
    if (_error != null && (_monthPage == null || !monthMatches)) {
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
                color: Colors.white,
                disabledColor: Colors.white,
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
                color: Colors.white,
                disabledColor: Colors.white,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _SummaryCard(
            monthLabel: formatMonthTr(_month),
            income: month.income,
            expense: month.expense,
            incomeChange: _change(month.income, _previousMonth?.income),
            expenseChange: _change(month.expense, _previousMonth?.expense),
            days: week,
            onOpenReports: widget.onOpenReports,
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
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => context.push('/history'),
                child: const Text('Tümünü gör'),
              ),
            ],
          ),
          if (recent.isEmpty)
            const AppEmpty(icon: Icons.receipt_long_outlined, message: 'Henüz işlem yok.')
          else
            for (final item in recent)
              _TransactionTile(
                key: ValueKey(item.id),
                item: item,
                onRemoved: () {
                  final page = _recent;
                  if (page == null) return;
                  setState(() {
                    _recent = TransactionPage(
                      items: [for (final current in page.items) if (current.id != item.id) current],
                      nextCursor: page.nextCursor,
                      income: page.income,
                      expense: page.expense,
                    );
                  });
                },
              ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: colors.expense)),
          ],
        ],
      ),
    );
  }
}

/// Change against the previous month. Hidden when the previous total is zero.
String? _change(Money current, Money? previous) {
  if (previous == null || previous.kurus <= 0) return null;
  final value = (current.kurus - previous.kurus) * 100 / previous.kurus;
  final digits = value.abs() >= 10 ? 0 : 1;
  final text = value.toStringAsFixed(digits).replaceAll('.', ',');
  return value > 0 ? '+$text%' : '$text%';
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.monthLabel,
    required this.income,
    required this.expense,
    required this.days,
    this.incomeChange,
    this.expenseChange,
    this.onOpenReports,
  });

  final String monthLabel;
  final Money income;
  final Money expense;
  final String? incomeChange;
  final String? expenseChange;
  final List<DayTotal> days;
  final VoidCallback? onOpenReports;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return GlowCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: CardHeading(icon: Icons.bar_chart_rounded, title: 'Aylık özet', subtitle: monthLabel),
            ),
          ),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              children: [
                _Amount(label: 'Gelir', value: income, change: incomeChange, tone: colors.income),
                VerticalDivider(width: 1, thickness: 1, color: colors.border),
                _Amount(label: 'Gider', value: expense, change: expenseChange, tone: colors.expense),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _NetSparkline(days: days, color: colors.primary),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: colors.border))),
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: OutlinedButton(
                onPressed: onOpenReports,
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.primary,
                  side: BorderSide(color: colors.primary.withValues(alpha: 0.55)),
                  minimumSize: const Size.fromHeight(44),
                  textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                child: const Text('Tüm raporu gör'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NetSparkline extends StatelessWidget {
  const _NetSparkline({required this.days, required this.color});

  final List<DayTotal> days;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hasData = days.any((day) => !day.isEmpty);
    return SizedBox(
      height: 96,
      child: hasData
          ? CustomPaint(
              painter: _SparklinePainter(
                values: [for (final day in days) (day.income.kurus - day.expense.kurus).toDouble()],
                color: color,
              ),
              child: const SizedBox.expand(),
            )
          : Center(
              child: Text('Son 7 günde işlem yok.', style: TextStyle(color: context.colors.textMuted)),
            ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final span = (maxValue - minValue).abs() < 0.001 ? 1.0 : maxValue - minValue;
    final points = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          size.width * i / (values.length - 1),
          size.height * 0.82 - ((values[i] - minValue) / span) * size.height * 0.62,
        ),
    ];

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final mid = Offset((current.dx + next.dx) / 2, (current.dy + next.dy) / 2);
      line.quadraticBezierTo(current.dx, current.dy, mid.dx, mid.dy);
    }
    line.lineTo(points.last.dx, points.last.dy);

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    final end = points.last;
    canvas.drawCircle(end, 10, Paint()..color = color.withValues(alpha: 0.25));
    canvas.drawCircle(end, 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _Amount extends StatelessWidget {
  const _Amount({required this.label, required this.value, required this.tone, this.change});

  final String label;
  final Money value;
  final Color tone;
  final String? change;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: context.colors.textMuted, fontSize: 12, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(
              value.format(),
              style: text.titleLarge?.copyWith(color: tone, fontWeight: FontWeight.w600, fontSize: 20),
            ),
            if (change != null) ...[
              const SizedBox(height: 4),
              Text(change!, style: TextStyle(color: tone, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ],
        ),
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

    return GlowCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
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
          label: 'Düzenli İşlemler',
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
          label: 'Aşamalar',
          expand: true,
          onPressed: () => context.push('/milestones'),
        ),
        const SizedBox(height: 10),
        DepthButton(
          icon: Icons.bolt_outlined,
          label: 'Seri',
          expand: true,
          onPressed: () => context.push('/streak'),
        ),
        const SizedBox(height: 10),
        DepthButton(
          icon: Icons.lightbulb_outline,
          label: 'Tavsiyeler',
          expand: true,
          onPressed: () => context.push('/advice'),
        ),
      ],
    );
  }
}

class _TransactionTile extends ConsumerStatefulWidget {
  const _TransactionTile({super.key, required this.item, required this.onRemoved});

  final TransactionItem item;
  final VoidCallback onRemoved;

  @override
  ConsumerState<_TransactionTile> createState() => _TransactionTileState();
}

class _TransactionTileState extends ConsumerState<_TransactionTile> with TickerProviderStateMixin {
  late final AnimationController _slide;
  late final AnimationController _collapse;

  double _dx = 0;
  double _from = 0;
  double _to = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 360))..addListener(_onSlide);
    _collapse = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  }

  @override
  void dispose() {
    _slide.dispose();
    _collapse.dispose();
    super.dispose();
  }

  void _onSlide() {
    if (!mounted) return;
    final t = Curves.easeOutCubic.transform(_slide.value);
    setState(() => _dx = _from + (_to - _from) * t);
  }

  Future<void> _glide(double target, Duration duration) {
    _slide.stop();
    _from = _dx;
    _to = target;
    _slide.duration = duration;
    return _slide.forward(from: 0);
  }

  Future<bool> _confirmDelete() async {
    final item = widget.item;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İşlemi sil'),
        content: Text('${item.category.name} · ${item.amount.format()} kalıcı olarak silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    try {
      await ref.read(transactionApiProvider).deleteTransaction(item.id);
      return true;
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
      return false;
    }
  }

  Future<void> _settle(double width, double velocity) async {
    final open = velocity < -700 || _dx.abs() > width * 0.34;
    await _glide(open ? -width : 0, Duration(milliseconds: open ? 280 : 420));
    if (!open || !mounted) return;
    _busy = true;
    final removed = await _confirmDelete();
    if (!mounted) return;
    if (!removed) {
      _busy = false;
      await _glide(0, const Duration(milliseconds: 420));
      return;
    }
    await _collapse.forward();
    if (!mounted) return;
    notifyTransactionsChanged(ref);
    widget.onRemoved();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final item = widget.item;
    final tone = item.isIncome ? colors.income : colors.expense;
    return AnimatedBuilder(
      animation: _collapse,
      builder: (context, child) {
        final factor = 1 - Curves.easeInOutCubic.transform(_collapse.value);
        if (factor == 0) return const SizedBox.shrink();
        return ClipRect(
          child: Align(alignment: Alignment.topCenter, heightFactor: factor, child: child),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final reveal = width == 0 ? 0.0 : Curves.easeOut.transform((_dx.abs() / width).clamp(0.0, 1.0));
            return Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.expense,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 22),
                        child: Opacity(
                          opacity: reveal,
                          child: Transform.scale(
                            scale: 0.7 + 0.3 * reveal,
                            child: Icon(Icons.delete_outline, color: colors.textPrimary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  onHorizontalDragStart: _busy ? null : (_) => _slide.stop(),
                  onHorizontalDragUpdate: _busy
                      ? null
                      : (details) {
                          setState(() => _dx = (_dx + details.delta.dx).clamp(-width, 0));
                        },
                  onHorizontalDragEnd: _busy
                      ? null
                      : (details) => _settle(width, details.velocity.pixelsPerSecond.dx),
                  child: Transform.translate(
                    offset: Offset(_dx, 0),
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        onTap: _busy || _dx != 0 ? null : () => context.push('/transactions/${item.id}', extra: item),
                        leading: CircleAvatar(
                          backgroundColor: colors.surfaceAlt,
                          child: Icon(categoryIcon(item.category.icon), color: item.category.color),
                        ),
                        title: Text(item.category.name),
                        subtitle: Text(
                          item.note == null
                              ? formatDateTr(item.occurredOn)
                              : '${formatDateTr(item.occurredOn)} · ${item.note}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          '${item.isIncome ? '+' : '−'}${item.amount.format()}',
                          style: TextStyle(color: tone, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
