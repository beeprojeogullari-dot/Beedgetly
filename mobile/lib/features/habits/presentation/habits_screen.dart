import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../reports/data/report_models.dart';
import '../../transactions/data/category_style.dart';
import '../data/habit_api.dart';
import '../data/habit_models.dart';
import 'habit_charts.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  HabitChartPeriod _period = HabitChartPeriod.day;
  DateTime _anchor = dateOnly(DateTime.now());
  HabitSummary? _summary;
  HabitChartPeriod? _loadedPeriod;
  DateTime? _loadedAnchor;
  List<HabitLogItem> _logs = [];
  String? _logCursor;
  bool _loadingMore = false;
  String? _error;
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  bool get _fresh =>
      _summary != null && _loadedPeriod == _period && _loadedAnchor != null && dateOnly(_loadedAnchor!) == dateOnly(_anchor);

  Future<void> _load() async {
    final loadId = ++_loadId;
    final period = _period;
    final anchor = _anchor;
    setState(() => _error = null);
    try {
      final api = ref.read(habitApiProvider);
      final summary = await api.summary(period: period, anchor: anchor);
      final logs = await api.logs(from: summary.start, to: summary.end);
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _summary = summary;
        _loadedPeriod = period;
        _loadedAnchor = anchor;
        _logs = logs.items;
        _logCursor = logs.nextCursor;
      });
    } catch (error) {
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _error = ApiException.from(error).message;
      });
    }
  }

  Future<void> _loadMoreLogs() async {
    final cursor = _logCursor;
    final summary = _summary;
    if (cursor == null || summary == null || _loadingMore) return;
    final loadId = _loadId;
    setState(() => _loadingMore = true);
    try {
      final logs = await ref.read(habitApiProvider).logs(from: summary.start, to: summary.end, cursor: cursor);
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _logs = [..._logs, ...logs.items];
        _logCursor = logs.nextCursor;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || loadId != _loadId) return;
      setState(() => _loadingMore = false);
      showMessage(context, ApiException.from(error).message);
    }
  }

  void _shift(int delta) {
    setState(() {
      _anchor = _shiftAnchor(_period, _anchor, delta);
      _error = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final today = dateOnly(DateTime.now());
    final fresh = _fresh;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Alışkanlıklar',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
        ),
        actions: [
          IconButton(
            tooltip: 'Tür ekle',
            onPressed: () async {
              final saved = await context.push<bool>('/habits/types/new');
              if (saved == true) _load();
            },
            icon: const Icon(Icons.category_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Kayıt ekle',
        onPressed: () async {
          final saved = await context.push<bool>('/habits/logs/new');
          if (saved == true) _load();
        },
        child: const Icon(Icons.add),
      ),
      body: !fresh && _error == null
          ? const AppLoading()
          : !fresh && _error != null
              ? AppErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      SegmentedButton<HabitChartPeriod>(
                        segments: const [
                          ButtonSegment(value: HabitChartPeriod.day, label: Text('Günlük')),
                          ButtonSegment(value: HabitChartPeriod.week, label: Text('Haftalık')),
                          ButtonSegment(value: HabitChartPeriod.month, label: Text('Aylık')),
                        ],
                        selected: {_period},
                        onSelectionChanged: (value) {
                          setState(() {
                            _period = value.first;
                            _error = null;
                          });
                          _load();
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Önceki dönem',
                            onPressed: _canGoBack(_period, _anchor) ? () => _shift(-1) : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Expanded(
                            child: Text(
                              _periodTitle(_period, _anchor),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Sonraki dönem',
                            onPressed: _canGoForward(_period, _anchor, today) ? () => _shift(1) : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                      _Cards(summary: _summary!),
                      const SizedBox(height: 8),
                      Text('Maliyet', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      HabitCostChart(series: _summary!.series),
                      const SizedBox(height: 16),
                      Text('Türlere göre', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      HabitDonut(slices: _summary!.byType),
                      const SizedBox(height: 16),
                      Text('Miktar', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      HabitQuantityChart(series: _summary!.series),
                      const SizedBox(height: 16),
                      Text('Kayıtlar', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      if (_logs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Bu dönemde kayıt yok. İstersen bir kayıt ekleyebilirsin.',
                            style: TextStyle(color: colors.textMuted),
                          ),
                        )
                      else
                        for (final log in _logs)
                          _LogTile(
                            log: log,
                            onTap: () async {
                              final saved = await context.push<bool>('/habits/logs/${log.id}', extra: log);
                              if (saved == true) _load();
                            },
                          ),
                      if (_logCursor != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _loadingMore ? null : _loadMoreLogs,
                            child: Text(_loadingMore ? 'Yükleniyor…' : 'Daha fazla kayıt'),
                          ),
                        ),
                      if (_error != null) Text(_error!, style: TextStyle(color: colors.expense)),
                    ],
                  ),
                ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards({required this.summary});

  final HabitSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final share = summary.incomeShare;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
        child: Row(
          children: [
            _Stat(label: 'Toplam', value: summary.totalCost.format()),
            _Stat(label: 'Yıllıklaştırılmış', value: summary.annualizedCost.format()),
            _Stat(
              label: 'Gelire oranı',
              value: share == null ? '—' : formatShare(share),
              color: share != null && share > 0.1 ? colors.warning : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: context.colors.textMuted, fontSize: 12)),
          const SizedBox(height: 6),
          Text(
            value,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log, required this.onTap});

  final HabitLogItem log;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(categoryIcon(log.habitType.icon), color: colors.primary),
        title: Text(log.habitType.name),
        subtitle: Text('${formatDateTr(log.occurredOn)} · ${log.quantity} ${log.habitType.unitLabel}'),
        trailing: Text(log.totalCost.format(), style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

DateTime _shiftAnchor(HabitChartPeriod period, DateTime anchor, int delta) {
  final day = dateOnly(anchor);
  return switch (period) {
    HabitChartPeriod.month => DateTime(day.year + delta),
    _ => DateTime(day.year, day.month + delta),
  };
}

bool _canGoForward(HabitChartPeriod period, DateTime anchor, DateTime today) {
  final day = dateOnly(anchor);
  return switch (period) {
    HabitChartPeriod.month => day.year < today.year,
    _ => DateTime(day.year, day.month).isBefore(DateTime(today.year, today.month)),
  };
}

bool _canGoBack(HabitChartPeriod period, DateTime anchor) {
  final day = dateOnly(anchor);
  return switch (period) {
    HabitChartPeriod.month => day.year > 2000,
    _ => DateTime(day.year, day.month).isAfter(DateTime(2000)),
  };
}

String _periodTitle(HabitChartPeriod period, DateTime anchor) {
  return switch (period) {
    HabitChartPeriod.month => '${anchor.year}',
    _ => formatMonthTr(anchor),
  };
}
