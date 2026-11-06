import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/card_heading.dart';
import '../../../core/widgets/glow_card.dart';
import '../../transactions/data/transaction_api.dart';
import '../data/report_api.dart';
import '../data/report_models.dart';
import '../data/report_period.dart';
import 'indicator_cards.dart';
import 'news_card.dart';
import 'report_charts.dart';

class ReportsTab extends ConsumerStatefulWidget {
  const ReportsTab({super.key, required this.active});

  final bool active;

  @override
  ConsumerState<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends ConsumerState<ReportsTab> {
  ReportPeriod _period = ReportPeriod.month;
  late DateTime _anchor = dateOnly(DateTime.now());
  ReportSummary? _summary;
  MarketSnapshot? _indicators;
  String? _error;
  String? _indicatorError;
  bool _loading = false;
  bool _indicatorLoading = false;
  int _request = 0;
  int _slice = 0;
  String _kind = 'expense';

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      Future.microtask(_load);
      Future.microtask(_loadIndicators);
    }
  }

  @override
  void didUpdateWidget(ReportsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      Future.microtask(_load);
      if (_indicators == null) Future.microtask(_loadIndicators);
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    final period = _period;
    final anchor = periodRange(period, _anchor).start;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await ref.read(reportApiProvider).summary(period: period, anchor: anchor);
      if (!mounted || request != _request) return;
      setState(() {
        _summary = summary;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _loadIndicators() async {
    setState(() => _indicatorLoading = true);
    try {
      final snapshot = await ref.read(reportApiProvider).indicators();
      if (!mounted) return;
      setState(() {
        _indicators = snapshot;
        _indicatorError = null;
        _indicatorLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _indicatorError = ApiException.from(error).message;
        _indicatorLoading = false;
      });
    }
  }

  void _setPeriod(ReportPeriod period) {
    if (period == _period) return;
    setState(() {
      _period = period;
      _kind = 'expense';
      _slice = 0;
    });
    _load();
  }

  void _shift(int delta) {
    final today = dateOnly(DateTime.now());
    if (delta > 0 && !canGoForward(_period, _anchor, today)) return;
    if (delta < 0 && !canGoBack(_period, _anchor)) return;
    setState(() => _anchor = shiftAnchor(_period, _anchor, delta));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(txRevisionProvider, (previous, next) {
      if (widget.active && previous != next) _load();
    });

    if (!widget.active && _summary == null && _error == null) {
      return const SizedBox.shrink();
    }
    if (_summary == null && _error == null) return const AppLoading();
    if (_error != null && _summary == null) {
      return AppErrorView(message: _error!, onRetry: _load);
    }

    final summary = _summary!;
    final colors = context.colors;
    final today = dateOnly(DateTime.now());
    final shown = periodRange(_period, _anchor);
    final slices = _kind == 'income' ? summary.incomeCategories : summary.expenseCategories;
    final emptyKind = _kind == 'income' ? 'Bu dönemde gelir kaydı yok.' : 'Bu dönemde gider kaydı yok.';

    return RefreshIndicator(
      onRefresh: () => Future.wait([_load(), _loadIndicators()]),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (_loading)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: colors.primary,
                backgroundColor: colors.surfaceAlt,
              ),
            ),
          IndicatorBoard(
            snapshot: _indicators,
            loading: _indicatorLoading,
            error: _indicatorError,
            onRetry: _loadIndicators,
          ),
          const SizedBox(height: 16),
          _PeriodSwitch(period: _period, onChanged: _setPeriod),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(
                tooltip: 'Önceki dönem',
                onPressed: canGoBack(_period, _anchor) ? () => _shift(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  formatPeriodTitle(_period, shown.start, shown.end),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Sonraki dönem',
                onPressed: canGoForward(_period, _anchor, today) ? () => _shift(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _TotalsCard(summary: summary),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: colors.expense)),
          ],
          const SizedBox(height: 16),
          if (summary.isEmpty)
            const ChartCard(
              title: 'Grafikler',
              child: ChartEmpty(message: 'Bu dönemde işlem yok.'),
            )
          else ...[
            ChartCard(
              title: 'Gelir ve gider',
              child: IncomeExpenseChart(series: summary.series),
            ),
            const SizedBox(height: 16),
            ChartCard(
              title: 'Kategori dağılımı',
              child: Column(
                children: [
                  _KindSwitch(
                    kind: _kind,
                    onChanged: (kind) => setState(() {
                      _kind = kind;
                      _slice = 0;
                    }),
                  ),
                  const SizedBox(height: 12),
                  CategoryDonut(
                    key: ValueKey(_kind),
                    kind: _kind,
                    slices: slices,
                    selected: _slice,
                    emptyMessage: emptyKind,
                    onSelect: (index) => setState(() => _slice = index),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ChartCard(
              title: 'Kümülatif Net Bakiye',
              child: NetLineChart(series: summary.series, netSeries: summary.netSeries),
            ),
          ],
          const SizedBox(height: 16),
          const NewsCard(),
        ],
      ),
    );
  }
}

class _PeriodSwitch extends StatelessWidget {
  const _PeriodSwitch({required this.period, required this.onChanged});

  final ReportPeriod period;
  final ValueChanged<ReportPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (value, label) in const [
          (ReportPeriod.week, 'Haftalık'),
          (ReportPeriod.month, 'Aylık'),
          (ReportPeriod.year, 'Yıllık'),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _Choice(
                label: label,
                selected: period == value,
                onTap: () => onChanged(value),
              ),
            ),
          ),
      ],
    );
  }
}

class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.kind, required this.onChanged});

  final String kind;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _Choice(label: 'Gider', selected: kind == 'expense', onTap: () => onChanged('expense')),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Choice(label: 'Gelir', selected: kind == 'income', onTap: () => onChanged('income')),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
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
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? colors.onPrimary : colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.summary});

  final ReportSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rate = summary.savingsRate;
    final rateColor = rate == null
        ? colors.textMuted
        : rate >= 0
            ? colors.income
            : colors.expense;
    return GlowCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        children: [
          const CardHeading(icon: Icons.account_balance_wallet_outlined, title: 'Dönem özeti'),
          const SizedBox(height: 18),
            Row(
              children: [
                _Stat(label: 'Gelir', value: summary.income.format(), tone: colors.income),
                _Stat(label: 'Gider', value: summary.expense.format(), tone: colors.expense),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Stat(
                  label: 'Net Bakiye',
                  value: summary.net.format(),
                  tone: summary.net.kurus >= 0 ? colors.income : colors.expense,
                ),
                _Stat(label: 'Tasarruf oranı', value: summary.savingsLabel, tone: rateColor),
              ],
            ),
          ],
        ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.tone});

  final String label;
  final String value;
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
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: tone, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
